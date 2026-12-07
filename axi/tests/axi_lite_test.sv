`ifndef AXI_LITE_TEST_SV
`define AXI_LITE_TEST_SV

class axi_lite_test extends axi_base_test;

  `uvm_component_utils(axi_lite_test)

  function new(string name = "axi_lite_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // Dat giao thuc la AXI4-Lite de checker ap rule tuong ung
    env_cfg.master_cfg[0].protocol = AXI4_LITE;
    env_cfg.slave_cfg[0].protocol  = AXI4_LITE;
  endfunction

  task run_phase(uvm_phase phase);
    axi_lite_wr_rd_seq lite_seq;
    
    phase.raise_objection(this);

    `uvm_info("TEST", "Starting AXI4-Lite Write/Read Test", UVM_NONE)
    lite_seq = axi_lite_wr_rd_seq::type_id::create("lite_seq");
    assert(lite_seq.randomize() with {
      num_regs == 8;
      base_addr == 32'h0000_0000;
    });
    lite_seq.start(env.master_agt[0].sequencer);
    `uvm_info("TEST", "AXI4-Lite Write/Read Test Completed", UVM_NONE)
    
    #100ns;
    phase.drop_objection(this);
  endtask

endclass : axi_lite_test

`endif
