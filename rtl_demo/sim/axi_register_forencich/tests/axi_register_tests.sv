// Cac test cho axi_register cua A. Forencich (phia sau la RAM AXI).
`ifndef AXI_REGISTER_TESTS_SV
`define AXI_REGISTER_TESTS_SV
`include "axi_base_test.sv"

class axi_register_basic_test extends axi_base_test;
  `uvm_component_utils(axi_register_basic_test)
  function new(string name = "axi_register_basic_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_1000, 32'hCAFE_BABE);
    check_reg(32'h0000_1000, 32'hCAFE_BABE);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi burst INCR4 roi doc lai (tu kiem tra, ID 1)
class axi_register_burst_test extends axi_base_test;
  `uvm_component_utils(axi_register_burst_test)
  function new(string name = "axi_register_burst_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("seq");
    phase.raise_objection(this);
    #50ns;
    if (!seq.randomize() with { addr == 32'h0000_2000; id == 1; len == 3; size == 2;
                                data[0] == 32'h1111_1111; data[1] == 32'h2222_2222;
                                data[2] == 32'h3333_3333; data[3] == 32'h4444_4444; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// 8 cap ghi / doc xen ke
class axi_register_stress_test extends axi_base_test;
  `uvm_component_utils(axi_register_stress_test)
  function new(string name = "axi_register_stress_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 8; i++) begin
      write_reg(32'h0000_1000 + i * 4, 32'h2000_0000 + i);
      read_reg(32'h0000_1000 + i * 4, d);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`include "axi_generic_tests.sv"

// Traffic nang cua VIP (axi_stress_test). RAM phia sau register slice (axi_ram) chi ho tro burst FIXED va INCR.
class axi_register_burst_stress_test extends axi_stress_test;
  `uvm_component_utils(axi_register_burst_stress_test)
  function new(string name = "axi_register_burst_stress_test", uvm_component parent = null);
    super.new(name, parent);
    wrap_en = 0;  fixed_en = 1;  run_vseq = 0;
  endfunction
endclass
// Test random generic cua VIP (phia sau la axi_ram: khong co WRAP)
class axi_register_vip_base_test extends axi_base_test;
  `uvm_component_utils(axi_register_vip_base_test)
  function new(string name = "axi_register_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    rand_wrap = 0;
  endfunction
endclass
`VIP_TEST_ON(axi_register_vip_rand_test, axi_rand_test_m, axi_register_vip_base_test)

`endif
