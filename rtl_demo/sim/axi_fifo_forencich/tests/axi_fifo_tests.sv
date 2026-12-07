// Cac test cho axi_fifo cua A. Forencich (phia sau la RAM AXI).
`ifndef AXI_FIFO_TESTS_SV
`define AXI_FIFO_TESTS_SV
`include "axi_base_test.sv"

class axi_fifo_basic_test extends axi_base_test;
  `uvm_component_utils(axi_fifo_basic_test)
  function new(string name = "axi_fifo_basic_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_1000, 32'h55AA_55AA);
    check_reg(32'h0000_1000, 32'h55AA_55AA);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi burst INCR4 roi doc lai (tu kiem tra, ID 2)
class axi_fifo_burst_test extends axi_base_test;
  `uvm_component_utils(axi_fifo_burst_test)
  function new(string name = "axi_fifo_burst_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("seq");
    phase.raise_objection(this);
    #50ns;
    if (!seq.randomize() with { addr == 32'h0000_3000; id == 2; len == 3; size == 2;
                                data[0] == 32'hA1A2_A3A4; data[1] == 32'hB1B2_B3B4;
                                data[2] == 32'hC1C2_C3C4; data[3] == 32'hD1D2_D3D4; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// 8 cap ghi / doc xen ke
class axi_fifo_stress_test extends axi_base_test;
  `uvm_component_utils(axi_fifo_stress_test)
  function new(string name = "axi_fifo_stress_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 8; i++) begin
      write_reg(32'h0000_2000 + i * 4, 32'h1000_0000 + i);
      read_reg(32'h0000_2000 + i * 4, d);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`include "axi_generic_tests.sv"

// Traffic nang cua VIP (axi_stress_test). RAM phia sau FIFO (axi_ram) chi ho tro burst FIXED va INCR.
class axi_fifo_burst_stress_test extends axi_stress_test;
  `uvm_component_utils(axi_fifo_burst_stress_test)
  function new(string name = "axi_fifo_burst_stress_test", uvm_component parent = null);
    super.new(name, parent);
    wrap_en = 0;  fixed_en = 1;  run_vseq = 0;
  endfunction
endclass
// Lam day FIFO du lieu ghi 8 phan tu: 100 burst dai voi BREADY giu thap
// 90% so chu ky, nen RAM giu lai du lieu ghi cua burst ke tiep
// trong khi master van tiep tuc gui
class axi_fifo_full_test extends axi_fifo_burst_stress_test;
  `uvm_component_utils(axi_fifo_full_test)
  function new(string name = "axi_fifo_full_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 100;
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.master_cfg[0].bready_backpressure_pct = 90;
    env_cfg.master_cfg[0].wvalid_gap_pct          = 0;
  endfunction
endclass
// Test random generic cua VIP (phia sau la axi_ram: khong co WRAP)
class axi_fifo_vip_base_test extends axi_base_test;
  `uvm_component_utils(axi_fifo_vip_base_test)
  function new(string name = "axi_fifo_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    rand_wrap = 0;
  endfunction
endclass
`VIP_TEST_ON(axi_fifo_vip_rand_test, axi_rand_test_m, axi_fifo_vip_base_test)

`endif
