`ifndef AXI_OOO_TEST_SV
`define AXI_OOO_TEST_SV

class axi_ooo_test extends axi_base_test;

  `uvm_component_utils(axi_ooo_test)

  function new(string name = "axi_ooo_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_master_ooo_seq seq;
    
    phase.raise_objection(this);
    
    seq = axi_master_ooo_seq::type_id::create("seq");
    `uvm_info("TEST", "Starting OOO Sequence", UVM_NONE)
    seq.start(env.master_agt[0].sequencer);
    `uvm_info("TEST", "OOO Sequence Completed", UVM_NONE)
    
    #200ns;
    phase.drop_objection(this);
  endtask

endclass : axi_ooo_test

`endif
