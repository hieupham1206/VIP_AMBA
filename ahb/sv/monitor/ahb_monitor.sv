// Monitor AHB, dung cho ca agent master va agent slave.

`ifndef AHB_MONITOR_SV
`define AHB_MONITOR_SV

class ahb_monitor extends uvm_monitor;
  `uvm_component_utils(ahb_monitor)

  ahb_agent_cfg  cfg;
  virtual ahb_if vif;

  uvm_analysis_port #(ahb_seq_item) ap;

  function new(string name = "ahb_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db#(ahb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "ahb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Thu thap tu luc nha reset cho toi khi HRESETn xuong
  virtual task run_phase(uvm_phase phase);
    forever begin
      wait (vif.HRESETn === 1'b1);
      fork begin
        fork
          collect_transfers();
          @(negedge vif.HRESETn);
        join_any
        disable fork;
      end join
      `uvm_info(get_type_name(), "Bus reset: transfers in progress dropped", UVM_MEDIUM)
    end
  endtask

  virtual task collect_transfers();
    ahb_seq_item cur_item;   // transfer dang o data phase
    int unsigned idle_cnt = 0, busy_cnt = 0;   // so chu ky IDLE / BUSY duoc nhan tu transfer truoc
    forever begin
      @(vif.monitor_cb);
      if (vif.monitor_cb.HREADY !== 1'b1) begin
        if (cur_item != null) cur_item.resp_delay++;
        continue;
      end
      // HREADY = 1: data phase dang chay (neu co) ket thuc o day
      if (cur_item != null) begin
        cur_item.resp = ahb_resp_e'(vif.monitor_cb.HRESP);
        // chu ky dau cua ERROR hai chu ky khong tinh la wait state
        if (cur_item.resp == AHB_ERROR && cur_item.resp_delay > 0) cur_item.resp_delay--;
        if (cur_item.direction == AHB_WRITE) cur_item.wdata = vif.monitor_cb.HWDATA;
        else                                 cur_item.rdata = vif.monitor_cb.HRDATA;
        ap.write(cur_item);
        cur_item = null;
      end
      // ... va address phase tren bus (neu co) duoc nhan
      if (vif.monitor_cb.HSEL !== 1'b0 && vif.monitor_cb.HTRANS inside {AHB_NONSEQ, AHB_SEQ}) begin
        cur_item = ahb_seq_item::type_id::create("mon_item");
        cur_item.delay       = idle_cnt;
        cur_item.busy_cycles = busy_cnt;
        cur_item.lock        = (vif.monitor_cb.HMASTLOCK === 1'b1);
        idle_cnt = 0;  busy_cnt = 0;
        cur_item.addr      = vif.monitor_cb.HADDR;
        cur_item.trans     = ahb_trans_e'(vif.monitor_cb.HTRANS);
        cur_item.direction = ahb_direction_e'(vif.monitor_cb.HWRITE);
        cur_item.size      = ahb_size_e'(vif.monitor_cb.HSIZE);
        cur_item.burst     = ahb_burst_e'(vif.monitor_cb.HBURST);
        cur_item.prot      = vif.monitor_cb.HPROT;
        cur_item.resp_delay = 0;
      end
      else if (vif.monitor_cb.HSEL !== 1'b0 && vif.monitor_cb.HTRANS === AHB_BUSY) busy_cnt++;
      else idle_cnt++;
    end
  endtask

endclass : ahb_monitor

`endif // AHB_MONITOR_SV
