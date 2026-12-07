`ifndef AXI_VIRTUAL_SEQUENCER_SV
`define AXI_VIRTUAL_SEQUENCER_SV

// Virtual sequencer cua environment AXI (env.vsqr): giu handle toi
// sequencer cua cac agent active, axi_env gan trong connect_phase.
class axi_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);
  `uvm_component_utils(axi_virtual_sequencer)

  axi_master_sequencer master_sqr[];
  axi_slave_sequencer  slave_sqr[];

  function new(string name = "axi_virtual_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : axi_virtual_sequencer

`endif // AXI_VIRTUAL_SEQUENCER_SV
