`ifndef AXI_RTL_TEST_SV
`define AXI_RTL_TEST_SV

class axi_rtl_test extends axi_base_test;

  `uvm_component_utils(axi_rtl_test)

  function new(string name = "axi_rtl_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // use_rtl_dut = 1 da la mac dinh trong axi_base_test,
  // nen agent slave tu dong PASSIVE (RAM RTL tra loi).

  task run_phase(uvm_phase phase);
    axi_vseq_sanity vseq;
    
    phase.raise_objection(this);
    
    vseq = axi_vseq_sanity::type_id::create("vseq");
    `uvm_info("TEST", "Starting VSEQ against RTL", UVM_NONE)
    vseq.start(env.vsqr);
    `uvm_info("TEST", "VSEQ Completed successfully with RTL", UVM_NONE)
    
    #100ns;
    phase.drop_objection(this);
  endtask

endclass : axi_rtl_test

`endif
