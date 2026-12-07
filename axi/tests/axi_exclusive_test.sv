`ifndef AXI_EXCLUSIVE_TEST_SV
`define AXI_EXCLUSIVE_TEST_SV

class axi_exclusive_test extends axi_base_test;

  `uvm_component_utils(axi_exclusive_test)

  function new(string name = "axi_exclusive_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_vseq_exclusive vseq;
    
    phase.raise_objection(this);
    
    vseq = axi_vseq_exclusive::type_id::create("vseq");
    `uvm_info("TEST", "Starting VSEQ Exclusive", UVM_NONE)
    vseq.start(env.vsqr);
    `uvm_info("TEST", "VSEQ Exclusive Completed", UVM_NONE)
    
    #100ns;
    phase.drop_objection(this);
  endtask

endclass : axi_exclusive_test

`endif
