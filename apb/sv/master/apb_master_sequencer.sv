// Sequencer master APB.

`ifndef APB_MASTER_SEQUENCER_SV
`define APB_MASTER_SEQUENCER_SV

class apb_master_sequencer extends uvm_sequencer #(apb_seq_item);

  `uvm_component_utils(apb_master_sequencer)

  // Handle cau hinh
  apb_agent_cfg cfg;

  // Constructor
  function new(string name = "apb_master_sequencer", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (cfg == null) begin
      if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal(get_type_name(), "Master config not found in config_db")
    end
  endfunction

endclass : apb_master_sequencer

`endif // APB_MASTER_SEQUENCER_SV
