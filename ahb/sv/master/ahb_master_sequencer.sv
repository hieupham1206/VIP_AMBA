`ifndef AHB_MASTER_SEQUENCER_SV
`define AHB_MASTER_SEQUENCER_SV

class ahb_master_sequencer extends uvm_sequencer #(ahb_seq_item);
  `uvm_component_utils(ahb_master_sequencer)

  ahb_agent_cfg cfg;   // cau hinh cua agent (ahb_master_agent gan)

  function new(string name = "ahb_master_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction

endclass : ahb_master_sequencer

`endif // AHB_MASTER_SEQUENCER_SV
