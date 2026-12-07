// Monitor APB, dung cho ca agent master va agent slave.

`ifndef APB_MONITOR_SV
`define APB_MONITOR_SV

class apb_monitor extends uvm_monitor;

  `uvm_component_utils(apb_monitor)

  apb_agent_cfg  cfg;
  virtual apb_if vif;

  uvm_analysis_port #(apb_seq_item) ap;

  function new(string name = "apb_monitor", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "apb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Thu thap tu luc nha reset cho toi khi PRESETn xuong
  virtual task run_phase(uvm_phase phase);
    forever begin
      wait (vif.PRESETn === 1'b1);
      fork begin
        fork
          collect_transfers();
          @(negedge vif.PRESETn);
        join_any
        disable fork;
      end join
      `uvm_info(get_type_name(), "Bus reset: transfer in progress dropped", UVM_MEDIUM)
    end
  endtask

  virtual task collect_transfers();
    forever begin
      apb_seq_item item;
      int unsigned idle = 0;   // so chu ky khong co PSEL giua transfer truoc va SETUP nay
      // SETUP phase: PSEL=1, PENABLE=0
      do begin
        @(vif.monitor_cb);
        if (vif.monitor_cb.PSEL !== 1'b1) idle++;
      end while (!(vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b0));
      item = apb_seq_item::type_id::create("mon_item");
      item.delay     = idle;
      item.addr      = vif.monitor_cb.PADDR;
      item.direction = apb_direction_e'(vif.monitor_cb.PWRITE);
      item.prot      = vif.monitor_cb.PPROT;
      if (item.direction == APB_WRITE) begin
        item.data = vif.monitor_cb.PWDATA;
        item.strb = (cfg.apb_version == APB3) ? '1 : vif.monitor_cb.PSTRB;   // APB3: ghi ca do rong bus
      end
      // ACCESS phase ket thuc: PSEL=1, PENABLE=1, PREADY=1
      item.resp_delay = 0;
      forever begin
        @(vif.monitor_cb);
        if (vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE && vif.monitor_cb.PREADY) break;
        if (vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE) item.resp_delay++;
      end
      if (item.direction == APB_READ) item.rdata = vif.monitor_cb.PRDATA;
      item.resp = apb_resp_e'(vif.monitor_cb.PSLVERR);
      if (cfg.addr_in_range(item.addr)) begin
        ap.write(item);
        `uvm_info(get_type_name(), $sformatf("Collected: %s", item.convert2string()), UVM_HIGH)
      end
    end
  endtask

endclass : apb_monitor

`endif // APB_MONITOR_SV
