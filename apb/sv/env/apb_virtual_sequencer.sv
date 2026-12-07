`ifndef APB_VIRTUAL_SEQUENCER_SV
`define APB_VIRTUAL_SEQUENCER_SV

// Virtual sequencer cua environment APB (env.vsqr): giu handle toi
// sequencer cua cac agent active, apb_env gan trong connect_phase.
class apb_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);
  `uvm_component_utils(apb_virtual_sequencer)

  apb_master_sequencer master_sqr[];
  apb_slave_sequencer  slave_sqr[];

  function new(string name = "apb_virtual_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_virtual_sequencer

`endif // APB_VIRTUAL_SEQUENCER_SV
