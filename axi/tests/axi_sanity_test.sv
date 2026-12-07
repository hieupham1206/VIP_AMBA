`ifndef AXI_SANITY_TEST_SV
`define AXI_SANITY_TEST_SV

class axi_sanity_test extends axi_base_test;

  `uvm_component_utils(axi_sanity_test)

  function new(string name = "axi_sanity_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_vseq_sanity vseq;
    
    phase.raise_objection(this);
    
    vseq = axi_vseq_sanity::type_id::create("vseq");
    `uvm_info("TEST", "Starting VSEQ Sanity", UVM_NONE)
    vseq.start(env.vsqr);
    `uvm_info("TEST", "VSEQ Sanity Completed", UVM_NONE)
    
    #100ns;
    phase.drop_objection(this);
  endtask

endclass : axi_sanity_test

`endif
