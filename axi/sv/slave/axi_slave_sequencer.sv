`ifndef AXI_SLAVE_SEQUENCER_SV
`define AXI_SLAVE_SEQUENCER_SV

class axi_slave_sequencer extends uvm_sequencer #(axi_seq_item);
  
  `uvm_component_utils(axi_slave_sequencer)

  axi_agent_cfg cfg;   // cau hinh cua agent (axi_slave_agent gan)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

endclass : axi_slave_sequencer

`endif
