`ifndef APB_MASTER_AGENT_SV
`define APB_MASTER_AGENT_SV

// Agent master APB - cung cau truc trong ca VIP APB, AHB va AXI:
//   luon co monitor; co driver + sequencer khi cfg.is_active == UVM_ACTIVE;
//   ap chuyen tiep transaction cua monitor.
class apb_master_agent extends uvm_agent;
  `uvm_component_utils(apb_master_agent)

  apb_agent_cfg        cfg;
  apb_master_driver    driver;
  apb_master_sequencer sequencer;
  apb_monitor          monitor;
  uvm_analysis_port #(apb_seq_item) ap;

  function new(string name = "apb_master_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "apb_agent_cfg not found in config_db")
    monitor = apb_monitor::type_id::create("monitor", this);
    if (cfg.is_active == UVM_ACTIVE) begin
      driver    = apb_master_driver::type_id::create("driver", this);
      sequencer = apb_master_sequencer::type_id::create("sequencer", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ap = monitor.ap;
    if (cfg.is_active == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass : apb_master_agent

`endif // APB_MASTER_AGENT_SV
