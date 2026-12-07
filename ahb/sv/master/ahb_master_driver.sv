`ifndef AHB_MASTER_DRIVER_SV
`define AHB_MASTER_DRIVER_SV

class ahb_master_driver extends uvm_driver #(ahb_seq_item);
  `uvm_component_utils(ahb_master_driver)
  `uvm_register_cb(ahb_master_driver, ahb_master_driver_cb)

  bit [3:0] burst_prot;   // HPROT cua burst dang chay
  bit [2:0] burst_size;   // HSIZE cua burst dang chay
  bit       burst_lock;   // HMASTLOCK cua burst dang chay

  virtual ahb_if vif;
  ahb_agent_cfg  cfg;

  function new(string name = "ahb_master_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(ahb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "ahb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Master pipeline 2 tang
  //   Address phase cua transfer N+1 chong len data phase cua transfer N.
  //   BUSY: truoc beat SEQ co busy_cycles = n, master lai HTRANS = BUSY
  //   voi address va control cua beat do trong n chu ky duoc nhan (IHI 0033 3.2).
  //   item.delay cua NONSEQ: so transfer IDLE chen truoc no.
  //   Transfer locked: HMASTLOCK theo item.lock (thuoc tinh cua burst, lay
  //   tu beat NONSEQ). Sau chuoi locked master chen mot transfer IDLE
  //   truoc transfer khong locked tiep theo (IHI 0033A 3.5, khuyen nghi).
  //   Xu ly ERROR theo ARM IHI 0033A 5.1.3: khi lay mau duoc chu ky ERROR
  //   dau tien (HREADY=0, HRESP=1), master lai IDLE trong chu ky thu hai,
  //   huy address phase dang cho:
  //     - NONSEQ bi huy (transfer doc lap) se duoc phat lai sau do
  //     - cac beat SEQ con lai cua burst loi bi bo
  //   Khi cfg.continue_after_error = 1 master giu address phase dang cho
  //   va chay het burst (lua chon con lai cua 5.1.3).
  int unsigned n_error_resp     = 0;
  int unsigned n_retried        = 0;
  int unsigned n_burst_beats_cancelled = 0;
  int unsigned n_busy_cycles    = 0;
  int unsigned n_injected       = 0;
  int unsigned n_aborted        = 0;   // so item bi cat ngang do reset bus
  int unsigned n_locked         = 0;   // so transfer locked da phat
  int unsigned n_idle_after_lock = 0;  // so transfer IDLE chen sau chuoi locked

  // Trang thai pipeline
  ahb_seq_item data_item;    // transfer dang o data phase
  ahb_seq_item next_item;    // transfer dang o address phase (chua goi item_done)
  ahb_seq_item retry_item;   // NONSEQ bi huy do ERROR, se phat lai ngay sau (chua goi item_done)
  ahb_seq_item hold_item;    // NONSEQ dang doi sau cac transfer IDLE (item.delay, cuoi chuoi locked; chua goi item_done)

  // Khi reset, cac item dang do duoc ket thuc voi aborted = 1 va driver
  // chay lai tu gia tri reset sau khi HRESETn nha ra
  virtual task run_phase(uvm_phase phase);
    forever begin
      reset_signals();
      wait (vif.HRESETn === 1'b1);
      @(vif.master_cb);
      fork begin
        fork
          drive_pipeline();
          @(negedge vif.HRESETn);
        join_any
        disable fork;
      end join
      abort_pending();
    end
  endtask

  // Beat khong bao gio len bus (bi bo sau ERROR hoac reset):
  // goi item_done, va tra response ma sequence dang doi
  virtual function void end_beat(ahb_seq_item it);
    seq_item_port.item_done();
    if (it.want_response) begin
      ahb_seq_item rsp;
      $cast(rsp, it.clone());
      rsp.set_id_info(it);
      seq_item_port.put_response(rsp);
    end
  endfunction

  // Reset cat ngang pipeline: tra cac item dang do lai cho sequence
  virtual function void abort_pending();
    if (next_item != null) begin
      next_item.aborted = 1;  n_aborted++;
      end_beat(next_item);
    end
    if (retry_item != null) begin
      retry_item.aborted = 1; n_aborted++;
      end_beat(retry_item);
    end
    if (hold_item != null) begin
      hold_item.aborted = 1;  n_aborted++;
      end_beat(hold_item);
    end
    if (data_item != null && data_item.want_response) begin
      ahb_seq_item rsp;
      data_item.aborted = 1;  n_aborted++;
      $cast(rsp, data_item.clone());
      rsp.set_id_info(data_item);
      seq_item_port.put_response(rsp);
    end
    next_item = null; retry_item = null; hold_item = null; data_item = null;
    `uvm_info(get_type_name(), "Bus reset: pipeline aborted", UVM_MEDIUM)
  endfunction

  virtual task drive_pipeline();
    bit data_phase_active = 0;
    bit err_cancelled     = 0;       // address phase da bi huy cho ERROR nay
    bit burst_aborted     = 1;       // bo cac beat SEQ cho toi NONSEQ tiep theo (sau reset thi khong co beat nao dang chay)
    bit after_reset       = 1;       // so beat bi bo vi reset cat burst cua chung
    bit addr_is_busy      = 0;       // address phase tren bus la BUSY cho next_item
    int unsigned busy_left = 0;      // so chu ky BUSY con phai duoc nhan truoc next_item
    bit wait_changed      = 0;       // da ap dung AHB_INJ_ADDR_CHANGE_IN_WAIT
    bit last_locked       = 0;       // address phase duoc nhan gan nhat la locked
    int unsigned idle_left = 0;      // so transfer IDLE con phai duoc nhan truoc hold_item
    bit idle_locked       = 0;       // IDLE tren bus giu HMASTLOCK CAO (dang trong chuoi locked)

    forever begin
      // Data phase bi dung
      if (vif.master_cb.HREADY !== 1'b1) begin
        if (vif.master_cb.HRESP === 1'b1 && !err_cancelled && cfg.continue_after_error) begin
          err_cancelled = 1;        // chu ky ERROR dau tien: burst van chay tiep
        end else if (vif.master_cb.HRESP === 1'b1 && !err_cancelled) begin
          // Chu ky ERROR dau tien: huy address phase dang cho
          if (next_item != null) begin
            if (next_item.trans == AHB_SEQ) begin
              next_item.resp = AHB_ERROR;
              end_beat(next_item);
              burst_aborted = 1;
              after_reset   = 0;
              n_burst_beats_cancelled++;
            end else begin
              retry_item = next_item;
            end
            next_item = null;
          end
          addr_is_busy = 0;
          busy_left    = 0;
          vif.master_cb.HTRANS <= AHB_IDLE;
          err_cancelled = 1;
        end else if (next_item != null && next_item.inject == AHB_INJ_ADDR_CHANGE_IN_WAIT && !wait_changed) begin
          // Co y vi pham giao thuc: doi address phase dang cho trong luc bi dung
          vif.master_cb.HADDR <= next_item.addr ^ (32'h1 << (next_item.size + 4));
          wait_changed = 1;
          n_injected++;
        end
        @(vif.master_cb);
        continue;
      end
      err_cancelled = 0;

      // Data phase ket thuc (HREADY=1)
      if (data_phase_active) begin
        if (data_item != null) begin
          if (data_item.direction == AHB_READ)
            data_item.rdata = vif.master_cb.HRDATA;
          data_item.resp = ahb_resp_e'(vif.master_cb.HRESP);
          if (vif.master_cb.HRESP === 1'b1) n_error_resp++;
          if (data_item.want_response) begin
            ahb_seq_item rsp;
            $cast(rsp, data_item.clone());
            rsp.set_id_info(data_item);
            seq_item_port.put_response(rsp);
          end
        end
        data_phase_active = 0;
        data_item = null;
      end

      // Address phase duoc nhan
      if (next_item != null && addr_is_busy) begin
        // Transfer BUSY duoc nhan: no co data phase nhung khong co du lieu, va
        // beat SEQ ma no bao truoc van dang cho
        vif.master_cb.HWDATA <= '0;
        n_busy_cycles++;
        if (busy_left > 0) busy_left--;
      end else if (next_item != null) begin
        // NONSEQ/SEQ duoc nhan -> chuyen thanh data phase
        data_item = next_item;
        data_phase_active = 1;
        last_locked = data_item.lock;
        if (data_item.lock) n_locked++;
        if (data_item.direction == AHB_WRITE)
          vif.master_cb.HWDATA <= route_wdata(data_item);
        else
          vif.master_cb.HWDATA <= '0;
        // Address phase xong: nha sequence de no gui beat tiep theo
        seq_item_port.item_done();
        next_item = null;
      end else begin
        vif.master_cb.HWDATA <= '0;
        last_locked = idle_locked;   // IDLE duoc nhan (ket thuc chuoi locked, tru khi HMASTLOCK van CAO)
        if (idle_left > 0) idle_left--;
      end

      // Chon address phase tiep theo
      if (next_item == null) begin
        if (retry_item != null) begin
          next_item  = retry_item;
          retry_item = null;
          n_retried++;
        end else if (hold_item != null && idle_left == 0 && (!last_locked || hold_item.lock)) begin
          next_item = hold_item;
          hold_item = null;
        end else if (hold_item == null) begin
          seq_item_port.try_next_item(next_item);
          // Bo cac beat con lai cua burst da nhan ERROR
          while (next_item != null && burst_aborted && next_item.trans == AHB_SEQ) begin
            if (after_reset) begin next_item.aborted = 1; n_aborted++; end
            else             next_item.resp = AHB_ERROR;
            end_beat(next_item);
            n_burst_beats_cancelled++;
            seq_item_port.try_next_item(next_item);
          end
          if (next_item != null) begin
            burst_aborted = 0;
            after_reset   = 0;
            `uvm_do_callbacks(ahb_master_driver, ahb_master_driver_cb, pre_send(this, next_item))
            busy_left    = (next_item.trans == AHB_SEQ) ? next_item.busy_cycles : 0;
            wait_changed = 0;
            // Transfer IDLE truoc NONSEQ: so luong bang item.delay, va it nhat mot cai
            // o cuoi chuoi locked truoc transfer khong locked
            if (next_item.trans == AHB_NONSEQ && (next_item.delay > 0 || (last_locked && !next_item.lock))) begin
              if (last_locked && !next_item.lock) n_idle_after_lock++;
              idle_left = next_item.delay;
              hold_item = next_item;
              next_item = null;
            end
          end
        end
      end

      if (next_item != null) begin
        // HPROT va HMASTLOCK la thuoc tinh cua burst: beat SEQ/BUSY dung lai gia tri cua NONSEQ
        if (next_item.trans == AHB_NONSEQ) begin
          burst_prot = next_item.prot;
          burst_size = next_item.size;
          burst_lock = next_item.lock;
        end else begin
          next_item.prot = burst_prot;
          next_item.lock = burst_lock;
        end
        addr_is_busy = (busy_left > 0);
        vif.master_cb.HADDR     <= next_item.addr + ((next_item.inject == AHB_INJ_UNALIGNED) ? 1 : 0);
        vif.master_cb.HTRANS    <= addr_is_busy ? AHB_BUSY : next_item.trans;
        vif.master_cb.HWRITE    <= next_item.direction;
        vif.master_cb.HSIZE     <= (next_item.inject == AHB_INJ_SIZE_CHANGE_IN_BURST && next_item.trans == AHB_SEQ)
                                   ? ((burst_size == AHB_SIZE_8) ? AHB_SIZE_16 : AHB_SIZE_8) : next_item.size;
        vif.master_cb.HBURST    <= next_item.burst;
        vif.master_cb.HPROT     <= next_item.prot;
        vif.master_cb.HMASTLOCK <= next_item.lock;
        if (!addr_is_busy && next_item.inject inside {AHB_INJ_UNALIGNED, AHB_INJ_SIZE_CHANGE_IN_BURST}) n_injected++;
      end else begin
        // Khong co transfer moi -> lai IDLE len bus dia chi
        addr_is_busy = 0;
        // IDLE giua hai transfer locked van giu bus locked
        idle_locked = (hold_item != null && hold_item.lock && last_locked);
        vif.master_cb.HTRANS    <= AHB_IDLE;
        vif.master_cb.HADDR     <= '0;
        vif.master_cb.HWRITE    <= 1'b0;
        vif.master_cb.HMASTLOCK <= idle_locked;
      end

      @(vif.master_cb);
    end
  endtask

  // Du lieu ghi tren byte lane cua bus that: transfer hep hon bus duoc
  // nhan ban len moi nhom lane, nen cac lane HADDR chon se co du lieu
  function bit [AHB_MAX_DATA_WIDTH-1:0] route_wdata(ahb_seq_item it);
    int unsigned nb = 1 << it.size;
    int unsigned bus_bytes = cfg.data_width / 8;
    bit [AHB_MAX_DATA_WIDTH-1:0] w = '0;
    if (nb >= bus_bytes) return it.wdata;
    for (int g = 0; g < bus_bytes / nb; g++)
      for (int b = 0; b < nb; b++)
        w[(g*nb + b)*8 +: 8] = it.wdata[b*8 +: 8];
    return w;
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (n_error_resp > 0 || n_busy_cycles > 0 || n_injected > 0 || n_aborted > 0 || n_locked > 0)
      `uvm_info(get_type_name(), $sformatf("ERROR responses=%0d, NONSEQ retried=%0d, burst beats terminated=%0d, BUSY cycles=%0d, locked transfers=%0d (IDLE inserted after a locked sequence: %0d), injected violations=%0d, items aborted by reset=%0d",
                n_error_resp, n_retried, n_burst_beats_cancelled, n_busy_cycles, n_locked, n_idle_after_lock, n_injected, n_aborted), UVM_NONE)
  endfunction

  virtual task reset_signals();
    vif.master_cb.HADDR     <= '0;
    vif.master_cb.HTRANS    <= AHB_IDLE;
    vif.master_cb.HWRITE    <= 1'b0;
    vif.master_cb.HSIZE     <= AHB_SIZE_32;
    vif.master_cb.HBURST    <= AHB_SINGLE;
    vif.master_cb.HPROT     <= '0;
    vif.master_cb.HMASTLOCK <= 1'b0;
    vif.master_cb.HWDATA    <= '0;
  endtask

endclass : ahb_master_driver

`endif // AHB_MASTER_DRIVER_SV
