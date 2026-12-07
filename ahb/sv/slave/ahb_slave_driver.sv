`ifndef AHB_SLAVE_DRIVER_SV
`define AHB_SLAVE_DRIVER_SV

// Driver cho slave AHB active
//   - mo hinh bo nho theo byte (giu nguyen qua reset bus), size toi do rong bus
//   - wait state va ERROR hai chu ky lay tu cau hinh agent
//     (min/max_resp_delay, err_inject_pct), hoac theo tung transfer tu sequence
//     cua slave (resp_delay / resp)
//   - lai HREADYOUT; nhan address phase khi HSEL = 1 va HREADY = 1

class ahb_slave_driver extends uvm_driver #(ahb_seq_item);
  `uvm_component_utils(ahb_slave_driver)
  `uvm_register_cb(ahb_slave_driver, ahb_slave_driver_cb)

  int unsigned n_injected = 0;   // vi pham phia slave do callback tiem vao

  ahb_agent_cfg  cfg;
  virtual ahb_if vif;

  // Mo hinh bo nho associative theo byte
  bit [7:0] mem [bit [AHB_MAX_ADDR_WIDTH-1:0]];

  // Lenh ghi dang cho (ghi that vao cuoi data phase cua no)
  bit                          pending_write = 0;
  bit [AHB_MAX_ADDR_WIDTH-1:0] pending_write_addr = '0;
  bit [2:0]                    pending_write_size = '0;

  // Item cua sequence slave dang dung cho transfer hien tai
  ahb_seq_item cur_rsp;

  function new(string name = "ahb_slave_driver", uvm_component parent = null);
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

  // Output giu gia tri reset cho toi khi HRESETn nha ra; ngung tra loi
  // khi HRESETn xuong va chay lai sau lan nha tiep theo
  virtual task run_phase(uvm_phase phase);
    forever begin
      reset_signals();
      pending_write = 0;
      wait (vif.HRESETn === 1'b1);
      fork begin
        fork
          respond_loop();
          @(negedge vif.HRESETn);
        join_any
        disable fork;
      end join
      if (cur_rsp != null) begin
        seq_item_port.item_done();
        cur_rsp = null;
      end
    end
  endtask

  virtual task reset_signals();
    vif.slave_cb.HREADYOUT <= 1'b1;
    vif.slave_cb.HRDATA    <= '0;
    vif.slave_cb.HRESP     <= AHB_OKAY;
  endtask

  // Vong lap chinh: HREADYOUT = 1 o chu ky ranh; address phase hop le
  // (NONSEQ/SEQ, duoc chon, HREADY = 1) duoc tra loi o data phase ke tiep
  virtual task respond_loop();
    forever begin
      bit [AHB_MAX_ADDR_WIDTH-1:0] addr;
      bit                          write;
      bit [2:0]                    size;

      @(vif.slave_cb);

      // Lenh ghi lay HWDATA cua no o cuoi data phase
      if (vif.slave_cb.HREADY === 1'b1 && pending_write) begin
        write_memory(pending_write_addr, vif.slave_cb.HWDATA, pending_write_size);
        pending_write = 0;
      end

      // Neu chi co mot slave thi HREADY chinh la HREADYOUT cua slave nay; sau
      // decoder thi no la HREADYOUT cua slave dang giu data phase
      if (vif.slave_cb.HREADY === 1'b1 && vif.slave_cb.HSEL !== 1'b0 &&
          vif.slave_cb.HTRANS inside {AHB_NONSEQ, AHB_SEQ}) begin
        addr  = vif.slave_cb.HADDR;
        write = vif.slave_cb.HWRITE;
        size  = vif.slave_cb.HSIZE;
        drive_data_phase(addr, write, size);
      end else begin
        vif.slave_cb.HREADYOUT <= 1'b1;
        vif.slave_cb.HRESP     <= AHB_OKAY;
      end
    end
  endtask

  // Data phase: wait state, roi OKAY (truy cap bo nho) hoac ERROR hai chu ky
  virtual task drive_data_phase(bit [AHB_MAX_ADDR_WIDTH-1:0] addr, bit write, bit [2:0] size);
    int unsigned wait_cnt   = $urandom_range(cfg.min_resp_delay, cfg.max_resp_delay);
    bit          inject_err = ($urandom_range(0, 99) < cfg.err_inject_pct);

    // Response lay tu cau hinh, hoac tu sequence cua slave neu dang chay
    ahb_inject_e inject;
    seq_item_port.try_next_item(cur_rsp);
    if (cur_rsp != null) begin
      wait_cnt   = cur_rsp.resp_delay;
      inject_err = (cur_rsp.resp == AHB_ERROR);
    end

    // callback: co the doi cau tra loi hoac chon mot vi pham phia slave
    begin
      ahb_seq_item r = ahb_seq_item::type_id::create("slv_rsp");
      r.addr = addr;  r.direction = ahb_direction_e'(write);  r.size = ahb_size_e'(size);
      r.trans = ahb_trans_e'(vif.slave_cb.HTRANS);  r.burst = ahb_burst_e'(vif.slave_cb.HBURST);
      r.resp = inject_err ? AHB_ERROR : AHB_OKAY;  r.resp_delay = wait_cnt;
      `uvm_do_callbacks(ahb_slave_driver, ahb_slave_driver_cb, pre_respond(this, r))
      wait_cnt   = r.resp_delay;
      inject_err = (r.resp == AHB_ERROR);
      inject     = r.inject;
      if (inject inside {AHB_INJ_SLV_ERROR_ONE_CYCLE, AHB_INJ_SLV_RDATA_X}) n_injected++;
    end

    repeat (wait_cnt) begin
      vif.slave_cb.HREADYOUT <= 1'b0;
      vif.slave_cb.HRESP     <= AHB_OKAY;
      @(vif.slave_cb);
    end

    if (inject == AHB_INJ_SLV_ERROR_ONE_CYCLE) begin
      // vi pham: ERROR chi mot chu ky (HREADYOUT = 1 cung luc HRESP = ERROR)
      pending_write = 0;
      vif.slave_cb.HREADYOUT <= 1'b1;
      vif.slave_cb.HRESP     <= AHB_ERROR;
      vif.slave_cb.HRDATA    <= '0;
    end else if (inject_err) begin
      pending_write = 0;
      drive_error_response();
    end else begin
      vif.slave_cb.HREADYOUT <= 1'b1;
      vif.slave_cb.HRESP     <= AHB_OKAY;
      if (write) begin
        pending_write      = 1;
        pending_write_addr = addr;
        pending_write_size = size;
      end else
        vif.slave_cb.HRDATA <= (inject == AHB_INJ_SLV_RDATA_X) ? 'x : read_memory(addr, size);
    end

    if (cur_rsp != null) begin
      seq_item_port.item_done();
      cur_rsp = null;
    end
  endtask

  // ERROR hai chu ky (IHI 0033 5.1.3):
  //   chu ky 1: HREADYOUT = 0, HRESP = ERROR;  chu ky 2: HREADYOUT = 1, HRESP = ERROR
  // Chu ky 2 ket thuc o canh tiep theo, respond_loop lay mau o canh do.
  virtual task drive_error_response();
    vif.slave_cb.HREADYOUT <= 1'b0;
    vif.slave_cb.HRESP     <= AHB_ERROR;
    vif.slave_cb.HRDATA    <= '0;
    @(vif.slave_cb);
    vif.slave_cb.HREADYOUT <= 1'b1;
    vif.slave_cb.HRESP     <= AHB_ERROR;
  endtask

  // Ghi byte tu cac lane do dia chi chon trong do rong bus
  virtual function void write_memory(bit [AHB_MAX_ADDR_WIDTH-1:0] addr,
                                     bit [AHB_MAX_DATA_WIDTH-1:0] wdata, bit [2:0] size);
    int num_bytes = 1 << size;
    bit [AHB_MAX_ADDR_WIDTH-1:0] aligned_addr = (addr / num_bytes) * num_bytes;
    int bus_bytes   = cfg.data_width / 8;
    int lane_offset = (bus_bytes > 0) ? (aligned_addr % bus_bytes) : 0;
    for (int i = 0; i < num_bytes; i++)
      mem[aligned_addr + i] = wdata[(lane_offset + i)*8 +: 8];
    `uvm_info("SLV_MEM_WR", $sformatf("WRITE addr=0x%08h size=%0d data=0x%08h", aligned_addr, num_bytes, wdata), UVM_HIGH)
  endfunction

  virtual function bit [AHB_MAX_DATA_WIDTH-1:0] read_memory(bit [AHB_MAX_ADDR_WIDTH-1:0] addr, bit [2:0] size);
    bit [AHB_MAX_DATA_WIDTH-1:0] rdata = '0;
    int num_bytes = 1 << size;
    bit [AHB_MAX_ADDR_WIDTH-1:0] aligned_addr = (addr / num_bytes) * num_bytes;
    int bus_bytes   = cfg.data_width / 8;
    int lane_offset = (bus_bytes > 0) ? (aligned_addr % bus_bytes) : 0;
    for (int i = 0; i < num_bytes; i++)
      rdata[(lane_offset + i)*8 +: 8] = mem.exists(aligned_addr + i) ? mem[aligned_addr + i] : 8'h00;
    `uvm_info("SLV_MEM_RD", $sformatf("READ  addr=0x%08h size=%0d data=0x%08h", aligned_addr, num_bytes, rdata), UVM_HIGH)
    return rdata;
  endfunction

endclass : ahb_slave_driver

`endif // AHB_SLAVE_DRIVER_SV
