`ifndef AHB_MASTER_AGENT_SV
`define AHB_MASTER_AGENT_SV

// Agent master AHB - cung cau truc trong ca VIP APB, AHB va AXI:
//   luon co monitor; co driver + sequencer khi cfg.is_active == UVM_ACTIVE;
//   ap chuyen tiep transaction cua monitor.
class ahb_master_agent extends uvm_agent;
  `uvm_component_utils(ahb_master_agent)

  ahb_agent_cfg        cfg;
  ahb_master_driver    driver;
  ahb_master_sequencer sequencer;
  ahb_monitor          monitor;
  uvm_analysis_port #(ahb_seq_item) ap;

  function new(string name = "ahb_master_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(ahb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "ahb_agent_cfg not found in config_db")
    monitor = ahb_monitor::type_id::create("monitor", this);
    if (cfg.is_active == UVM_ACTIVE) begin
      driver    = ahb_master_driver::type_id::create("driver", this);
      sequencer = ahb_master_sequencer::type_id::create("sequencer", this);
      sequencer.cfg = cfg;
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ap = monitor.ap;
    if (cfg.is_active == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass : ahb_master_agent

`endif // AHB_MASTER_AGENT_SV
