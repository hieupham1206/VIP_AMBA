`ifndef AHB_SLAVE_SEQUENCER_SV
`define AHB_SLAVE_SEQUENCER_SV

// Ghi chu: voi agent slave kieu reactive, sequencer thuong chay mot sequence
// lap vo han de tra loi cac request tu driver.
class ahb_slave_sequencer extends uvm_sequencer #(ahb_seq_item);
  `uvm_component_utils(ahb_slave_sequencer)

  ahb_agent_cfg cfg;   // cau hinh cua agent (ahb_slave_agent gan)

  function new(string name = "ahb_slave_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction

endclass : ahb_slave_sequencer

`endif // AHB_SLAVE_SEQUENCER_SV
