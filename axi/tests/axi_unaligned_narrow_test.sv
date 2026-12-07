`ifndef AXI_UNALIGNED_NARROW_TEST_SV
`define AXI_UNALIGNED_NARROW_TEST_SV

class axi_unaligned_narrow_test extends axi_base_test;

  `uvm_component_utils(axi_unaligned_narrow_test)

  function new(string name = "axi_unaligned_narrow_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_unaligned_narrow_seq seq;
    
    phase.raise_objection(this);
    
    seq = axi_unaligned_narrow_seq::type_id::create("seq");
    `uvm_info("TEST", "Starting AXI4 Compliance Test (FIXED, WRAP, Narrow, Unaligned)", UVM_NONE)
    seq.start(env.master_agt[0].sequencer);
    `uvm_info("TEST", "AXI4 Compliance Test Completed", UVM_NONE)
    
    #100ns;
    phase.drop_objection(this);
  endtask

endclass : axi_unaligned_narrow_test

`endif
