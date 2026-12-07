// Slave APB active: mo hinh bo nho co PSTRB, wait state va PSLVERR.

`ifndef APB_SLAVE_DRIVER_SV
`define APB_SLAVE_DRIVER_SV

class apb_slave_driver extends uvm_driver #(apb_seq_item);

  `uvm_component_utils(apb_slave_driver)
  `uvm_register_cb(apb_slave_driver, apb_slave_driver_cb)

  apb_agent_cfg  cfg;
  virtual apb_if vif;

  // Mo hinh bo nho theo byte co san (giu nguyen qua reset bus)
  bit [7:0] mem[bit [APB_MAX_ADDR_WIDTH-1:0]];

  // Item cua sequence slave dang dung cho transfer hien tai
  apb_seq_item cur_rsp;

  int unsigned n_injected = 0;   // vi pham phia slave do callback tiem vao

  function new(string name = "apb_slave_driver", uvm_component parent);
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

  // Gia tri reset tren PRDATA/PREADY/PSLVERR khi PRESETn thap
  virtual task run_phase(uvm_phase phase);
    forever begin
      reset_signals();
      wait (vif.PRESETn === 1'b1);
      fork begin
        fork
          respond_transfers();
          @(negedge vif.PRESETn);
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
    vif.slave_cb.PREADY  <= 1'b1;
    vif.slave_cb.PRDATA  <= '0;
    vif.slave_cb.PSLVERR <= 1'b0;
  endtask

  virtual task respond_transfers();
    forever begin
      bit [APB_MAX_ADDR_WIDTH-1:0] cur_addr;
      bit                          cur_write;
      bit [APB_MAX_DATA_WIDTH-1:0] cur_wdata;
      bit [APB_MAX_STRB_WIDTH-1:0] cur_strb;
      int unsigned                 wait_cycles;
      bit                          is_error;
      apb_inject_e                 inject;

      // SETUP phase: PSEL=1, PENABLE=0
      do @(vif.slave_cb); while (!(vif.slave_cb.PSEL && !vif.slave_cb.PENABLE));

      cur_addr  = vif.slave_cb.PADDR;
      cur_write = vif.slave_cb.PWRITE;
      cur_wdata = vif.slave_cb.PWDATA;
      cur_strb  = (cfg.apb_version == APB3) ? '1 : vif.slave_cb.PSTRB;   // APB3 khong co PSTRB: ghi ca do rong bus

      // Response lay tu cau hinh, hoac tu sequence cua slave neu dang chay
      wait_cycles = $urandom_range(cfg.min_resp_delay, cfg.max_resp_delay);
      is_error    = (!cfg.addr_in_range(cur_addr) && cfg.has_error_response) ||
                    ($urandom_range(0, 99) < cfg.err_inject_pct);
      seq_item_port.try_next_item(cur_rsp);
      if (cur_rsp != null) begin
        wait_cycles = cur_rsp.resp_delay;
        is_error    = (cur_rsp.resp == APB_SLVERR);
      end

      // callback: co the doi cau tra loi hoac chon mot vi pham phia slave
      begin
        apb_seq_item r = apb_seq_item::type_id::create("slv_rsp");
        r.addr = cur_addr;  r.direction = apb_direction_e'(cur_write);  r.data = cur_wdata;  r.strb = cur_strb;
        r.resp = is_error ? APB_SLVERR : APB_OKAY;  r.resp_delay = wait_cycles;
        `uvm_do_callbacks(apb_slave_driver, apb_slave_driver_cb, pre_respond(this, r))
        wait_cycles = r.resp_delay;
        is_error    = (r.resp == APB_SLVERR);
        inject      = r.inject;
        if (inject == APB_INJ_SLV_PSLVERR_IN_WAIT && wait_cycles == 0) wait_cycles = 1;
        if (inject inside {APB_INJ_SLV_PSLVERR_IN_WAIT, APB_INJ_SLV_RDATA_X}) n_injected++;
      end

      if (wait_cycles > 0) begin
        vif.slave_cb.PREADY  <= 1'b0;
        vif.slave_cb.PSLVERR <= (inject == APB_INJ_SLV_PSLVERR_IN_WAIT);   // vi pham: PSLVERR truoc PREADY
        repeat (wait_cycles) @(vif.slave_cb);
      end

      vif.slave_cb.PREADY  <= 1'b1;
      vif.slave_cb.PSLVERR <= is_error;
      if (!cur_write) vif.slave_cb.PRDATA <= (inject == APB_INJ_SLV_RDATA_X) ? 'x : read_mem(cur_addr);

      // Canh ket thuc ACCESS phase
      @(vif.slave_cb);
      if (cur_write) begin
        if (!is_error) write_mem(cur_addr, cur_wdata, cur_strb);
        `uvm_info(get_type_name(), $sformatf("Slave WRITE: addr=0x%08h data=0x%08h strb=0x%01h err=%0b",
                  cur_addr, cur_wdata, cur_strb, is_error), UVM_LOW)
      end else begin
        `uvm_info(get_type_name(), $sformatf("Slave READ: addr=0x%08h data=0x%08h err=%0b",
                  cur_addr, read_mem(cur_addr), is_error), UVM_LOW)
      end

      // PSLVERR chi o chu ky ket thuc ACCESS
      vif.slave_cb.PSLVERR <= 1'b0;

      if (cur_rsp != null) begin
        seq_item_port.item_done();
        cur_rsp = null;
      end
    end
  endtask

  // Ghi byte theo PSTRB
  virtual function void write_mem(bit [APB_MAX_ADDR_WIDTH-1:0] addr,
                                  bit [APB_MAX_DATA_WIDTH-1:0] data,
                                  bit [APB_MAX_STRB_WIDTH-1:0] strb);
    int num_bytes = (cfg.data_width > 0) ? (cfg.data_width / 8) : APB_MAX_STRB_WIDTH;
    for (int i = 0; i < num_bytes; i++)
      if (strb[i]) mem[addr + i] = data[i*8 +: 8];
  endfunction

  virtual function bit [APB_MAX_DATA_WIDTH-1:0] read_mem(bit [APB_MAX_ADDR_WIDTH-1:0] addr);
    bit [APB_MAX_DATA_WIDTH-1:0] rdata = '0;
    int num_bytes = (cfg.data_width > 0) ? (cfg.data_width / 8) : APB_MAX_STRB_WIDTH;
    for (int i = 0; i < num_bytes; i++)
      if (mem.exists(addr + i)) rdata[i*8 +: 8] = mem[addr + i];
    return rdata;
  endfunction

endclass : apb_slave_driver

`endif // APB_SLAVE_DRIVER_SV
