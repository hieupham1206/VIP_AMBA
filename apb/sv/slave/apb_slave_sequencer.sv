// Sequencer slave APB.

`ifndef APB_SLAVE_SEQUENCER_SV
`define APB_SLAVE_SEQUENCER_SV

class apb_slave_sequencer extends uvm_sequencer #(apb_seq_item);

  `uvm_component_utils(apb_slave_sequencer)

  // Handle cau hinh
  apb_agent_cfg cfg;

  // Constructor
  function new(string name = "apb_slave_sequencer", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (cfg == null) begin
      if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal(get_type_name(), "Slave config not found in config_db")
    end
  endfunction

endclass : apb_slave_sequencer

`endif // APB_SLAVE_SEQUENCER_SV
