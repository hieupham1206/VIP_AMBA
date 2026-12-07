// Cac test cho ahb_inter cua Lattice (interconnect AHB 2x2).

`ifndef LATTICE_AHB_INTER_TESTS_SV
`define LATTICE_AHB_INTER_TESTS_SV

class lattice_ahb_inter_base_test extends ahb_base_test;
  `uvm_component_utils(lattice_ahb_inter_base_test)

  function new(string name = "lattice_ahb_inter_base_test", uvm_component parent = null);
    super.new(name, parent);
    mem_windows = '{32'h0000_0000, 32'h0000_2000};   // bo nho sau M00 va M01
  endfunction

  virtual function void configure_topology();
    env_cfg.num_masters = 2;   // VIP master tren S00 va S01
    env_cfg.num_slaves  = 3;
  endfunction

  // 8 lenh ghi pipeline roi 8 lenh doc tu base
  task bank(bit [31:0] base, bit [31:0] pattern);
    for (int i = 0; i < 8; i++) write_reg(base + i * 4, pattern + i);
    for (int i = 0; i < 8; i++) send_read(base + i * 4);
  endtask
endclass

class lattice_ahb_inter_m00_test extends lattice_ahb_inter_base_test;
  `uvm_component_utils(lattice_ahb_inter_m00_test)
  function new(string name = "lattice_ahb_inter_m00_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    bank(32'h0000_0000, 32'hAAAA_0000);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

class lattice_ahb_inter_m01_test extends lattice_ahb_inter_base_test;
  `uvm_component_utils(lattice_ahb_inter_m01_test)
  function new(string name = "lattice_ahb_inter_m01_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    bank(32'h0000_2000, 32'hBBBB_0000);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// 20 cap ghi / doc lai ngau nhien, dinh tuyen toi M00 hoac M01
class lattice_ahb_inter_crossbank_test extends lattice_ahb_inter_base_test;
  `uvm_component_utils(lattice_ahb_inter_crossbank_test)
  function new(string name = "lattice_ahb_inter_crossbank_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 20; i++) begin
      bit [31:0] a = (($urandom_range(0, 1)) ? 32'h0000_2000 : 32'h0000_0000) + $urandom_range(0, 63) * 4;
      write_reg(a, $urandom());
      send_read(a);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Cac test generic cua VIP AHB chay tren testbench nay (ca hai cua so bo nho)
`include "ahb_generic_tests.sv"
`VIP_TEST_ON(lattice_ahb_inter_stress_test,     ahb_stress_test_m,     lattice_ahb_inter_base_test)
`VIP_TEST_ON(lattice_ahb_inter_error_resp_test, ahb_error_resp_test_m, lattice_ahb_inter_base_test)
`VIP_TEST_ON(lattice_ahb_inter_rand_test,       ahb_rand_test_m,       lattice_ahb_inter_base_test)

// Truong hop bien: truy cap ngoai ca hai cua so bo nho, tu ca hai master
// (word don, roi mot burst INCR4 ma master huy khi gap ERROR).
// Default slave cua interconnect phai tra ERROR hai chu ky
class lattice_ahb_inter_unmapped_test extends lattice_ahb_inter_base_test;
  `uvm_component_utils(lattice_ahb_inter_unmapped_test)
  function new(string name = "lattice_ahb_inter_unmapped_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int m = 0; m < 2; m++) begin
      ahb_master_single_write_seq wr = ahb_master_single_write_seq::type_id::create("wr");
      ahb_master_single_read_seq  rd = ahb_master_single_read_seq::type_id::create("rd");
      ahb_burst_seq               b  = ahb_burst_seq::type_id::create("b");
      if (!wr.randomize() with { addr == 32'h0000_1000 + m * 'h100; size == AHB_SIZE_32; chk_resp == 1; exp_resp == AHB_ERROR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(master_sqr(m));
      if (!rd.randomize() with { addr == 32'h0000_1004 + m * 'h100; size == AHB_SIZE_32; wait_resp == 1; chk_resp == 1; exp_resp == AHB_ERROR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(master_sqr(m));
      if (!b.randomize() with { start_addr == 32'h0000_1010 + m * 'h100; burst == AHB_INCR4; size == AHB_SIZE_32; direction == AHB_WRITE; })
        `uvm_fatal(get_type_name(), "randomization failed")
      b.start(master_sqr(m));
      write_reg(32'h0000_0010 + m * 4, 32'h600D_0000 + m);   // truy cap binh thuong sau do
      send_read(32'h0000_0010 + m * 4);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
