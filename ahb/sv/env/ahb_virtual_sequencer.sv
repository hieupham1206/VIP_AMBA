`ifndef AHB_VIRTUAL_SEQUENCER_SV
`define AHB_VIRTUAL_SEQUENCER_SV

// Virtual sequencer cua environment AHB (env.vsqr): giu handle toi
// sequencer cua cac agent active, ahb_env gan trong connect_phase.
class ahb_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);
  `uvm_component_utils(ahb_virtual_sequencer)

  ahb_master_sequencer master_sqr[];
  ahb_slave_sequencer  slave_sqr[];

  function new(string name = "ahb_virtual_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : ahb_virtual_sequencer

`endif // AHB_VIRTUAL_SEQUENCER_SV
