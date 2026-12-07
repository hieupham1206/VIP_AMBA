// Driver master APB (IDLE, SETUP, ACCESS).

`ifndef APB_MASTER_DRIVER_SV
`define APB_MASTER_DRIVER_SV

class apb_master_driver extends uvm_driver #(apb_seq_item);

  `uvm_component_utils(apb_master_driver)
  `uvm_register_cb(apb_master_driver, apb_master_driver_cb)

  int unsigned n_injected = 0;
  int unsigned n_aborted  = 0;   // so item bi cat ngang do reset bus

  apb_agent_cfg  cfg;
  virtual apb_if vif;

  // Thoi diem cua clocking event gan nhat ma driver nay dong bo theo
  time last_cb_time = -1;

  // Item da lay tu sequencer nhung chua xong
  apb_seq_item cur_req;

  function new(string name = "apb_master_driver", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "apb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Reset: lai gia tri idle, doi PRESETn, chay toi khi no xuong,
  // ket thuc item dang do voi aborted = 1, roi chay lai
  virtual task run_phase(uvm_phase phase);
    forever begin
      drive_idle(1'b1);
      wait (vif.PRESETn === 1'b1);
      sync();
      fork begin
        fork
          drive_items();
          @(negedge vif.PRESETn);
        join_any
        disable fork;
      end join
      abort_pending();
    end
  endtask

  // Item duoc lay bang try_next_item o canh clock (giong master AHB va AXI),
  // nen reset khong bao gio cat ngang mot get_next_item dang cho
  virtual task drive_items();
    forever begin
      seq_item_port.try_next_item(cur_req);
      if (cur_req == null) begin
        sync();
        continue;
      end
      `uvm_do_callbacks(apb_master_driver, apb_master_driver_cb, pre_send(this, cur_req))
      `uvm_info(get_type_name(), $sformatf("Driving: %s", cur_req.convert2string()), UVM_HIGH)
      drive_transfer(cur_req);
      seq_item_port.item_done();
      cur_req = null;
    end
  endtask

  // Reset cat ngang item dang chay: tra no lai cho sequence
  virtual function void abort_pending();
    if (cur_req == null) return;
    cur_req.aborted = 1;
    n_aborted++;
    seq_item_port.item_done();
    cur_req = null;
    `uvm_info(get_type_name(), "Bus reset: transfer in progress aborted", UVM_MEDIUM)
  endfunction

  // Moi lan dong bo deu dung clocking event (@(vif.master_cb)) de cac
  // input lay mau (PREADY/PRDATA/PSLVERR) luon la gia tri cua chu ky vua
  // ket thuc. Doi @(posedge PCLK) roi moi doc clockvar la race, co the
  // lay mau cua chu ky truoc va ket thuc ACCESS phase trong khi slave
  // van dang chen wait state.
  virtual task sync();
    @(vif.master_cb);
    last_cb_time = $time;
  endtask

  virtual task drive_transfer(apb_seq_item item);

    // Item moi co the toi giua chu ky (vi du sau mot delay trong test).
    // Lenh lai dong bo phat ra luc do chi co hieu luc o canh tiep theo - cung
    // canh dung de vao ACCESS - lam mat SETUP phase. Vi vay dong bo lai
    // theo clock truoc; cac item lien tiep (phat ngay o canh ket thuc) van
    // giu timing ACCESS -> SETUP khong co khoang trong.
    if ($time != last_cb_time) sync();

    // So chu ky idle truoc transfer
    repeat (item.delay) begin
      drive_idle();
      sync();
    end

    // SETUP phase
    vif.master_cb.PADDR   <= item.addr;
    vif.master_cb.PSEL    <= 1'b1;
    vif.master_cb.PENABLE <= 1'b0;
    vif.master_cb.PWRITE  <= (item.direction == APB_WRITE);
    if (item.direction == APB_WRITE) begin
      vif.master_cb.PWDATA <= item.data;
      vif.master_cb.PSTRB  <= item.strb;
    end else begin
      vif.master_cb.PSTRB  <= (item.inject == APB_INJ_STRB_ON_READ) ? '1 : '0;
    end
    vif.master_cb.PPROT <= item.prot;
    if (item.inject != APB_INJ_NONE) n_injected++;
    if (item.inject == APB_INJ_NO_SETUP) begin
      // co y vi pham: vao thang ACCESS, bo chu ky SETUP
      vif.master_cb.PENABLE <= 1'b1;
    end else begin
      sync();
      // ACCESS phase
      vif.master_cb.PENABLE <= 1'b1;
    end

    // Doi transfer xong: PREADY lay mau duoc muc cao trong ACCESS
    do begin
      sync();
      if (vif.master_cb.PREADY !== 1'b1) begin
        if (item.inject == APB_INJ_ADDR_CHANGE_IN_WAIT) begin
          vif.master_cb.PADDR <= item.addr ^ 'h100;   // vi pham: PADDR doi trong luc cho
          item.inject = APB_INJ_NONE;
        end else if (item.inject == APB_INJ_ABORT) begin
          drive_idle();                               // vi pham: bo transfer truoc khi co PREADY
          sync();
          return;
        end
      end
    end while (vif.master_cb.PREADY !== 1'b1);

    // Lay response (gia tri lay mau o canh ket thuc)
    if (item.direction == APB_READ) item.rdata = vif.master_cb.PRDATA;
    item.resp = apb_resp_e'(vif.master_cb.PSLVERR === 1'b1);

    // Ve idle sau khi transfer xong
    drive_idle();

  endtask

  // Bus idle. Giua cac transfer PADDR, PWRITE, PWDATA va PPROT giu gia tri cua
  // transfer truoc (IHI 0024C 3.1.2: khuyen nghi de giam cong suat); gia tri reset
  // (rst = 1) deu bang 0
  virtual task drive_idle(bit rst = 1'b0);
    vif.master_cb.PSEL    <= 1'b0;
    vif.master_cb.PENABLE <= 1'b0;
    vif.master_cb.PSTRB   <= '0;
    if (rst) begin
      vif.master_cb.PADDR  <= '0;
      vif.master_cb.PWDATA <= '0;
      vif.master_cb.PWRITE <= 1'b0;
      vif.master_cb.PPROT  <= '0;
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    if (n_injected > 0 || n_aborted > 0)
      `uvm_info(get_type_name(), $sformatf("injected violations=%0d, items aborted by reset=%0d",
                n_injected, n_aborted), UVM_NONE)
  endfunction

endclass : apb_master_driver

`endif // APB_MASTER_DRIVER_SV
