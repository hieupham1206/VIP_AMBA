// Cac test cho axi_axil_adapter cua A. Forencich (phia sau la RAM AXI).
`ifndef AXI_TO_AXIL_TESTS_SV
`define AXI_TO_AXIL_TESTS_SV
`include "axi_base_test.sv"

class axi_to_axil_basic_test extends axi_base_test;
  `uvm_component_utils(axi_to_axil_basic_test)
  function new(string name = "axi_to_axil_basic_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_1000, 32'h9988_7766);
    check_reg(32'h0000_1000, 32'h9988_7766);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi burst INCR4 roi doc lai (tu kiem tra, ID 3)
class axi_to_axil_burst_test extends axi_base_test;
  `uvm_component_utils(axi_to_axil_burst_test)
  function new(string name = "axi_to_axil_burst_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("seq");
    phase.raise_objection(this);
    #50ns;
    if (!seq.randomize() with { addr == 32'h0000_4000; id == 3; len == 3; size == 2;
                                data[0] == 32'hA0B0_C0D0; data[1] == 32'hA1B1_C1D1;
                                data[2] == 32'hA2B2_C2D2; data[3] == 32'hA3B3_C3D3; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// 8 cap ghi / doc xen ke
class axi_to_axil_stress_test extends axi_base_test;
  `uvm_component_utils(axi_to_axil_stress_test)
  function new(string name = "axi_to_axil_stress_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 8; i++) begin
      write_reg(32'h0000_1000 + i * 4, 32'h3000_0000 + i);
      read_reg(32'h0000_1000 + i * 4, d);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`include "axi_generic_tests.sv"

// Traffic nang cua VIP (axi_stress_test). Adapter tach moi burst thanh cac transfer AXI4-Lite tang dan (khong dung AxBURST).
class axi_to_axil_burst_stress_test extends axi_stress_test;
  `uvm_component_utils(axi_to_axil_burst_stress_test)
  function new(string name = "axi_to_axil_burst_stress_test", uvm_component parent = null);
    super.new(name, parent);
    wrap_en = 0;  fixed_en = 0;  run_vseq = 0;
    num_trans = 1000;   // truong hop burst ghi doi WVALID trong STATE_DATA hiem khi xay ra
  endfunction
endclass
// Test random generic cua VIP (chi burst INCR: adapter bo qua AxBURST)
class axi_to_axil_vip_base_test extends axi_base_test;
  `uvm_component_utils(axi_to_axil_vip_base_test)
  function new(string name = "axi_to_axil_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    rand_wrap  = 0;
    rand_fixed = 0;
  endfunction
endclass
`VIP_TEST_ON(axi_to_axil_vip_rand_test, axi_rand_test_m, axi_to_axil_vip_base_test)

`endif
