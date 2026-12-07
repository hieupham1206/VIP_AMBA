// Cac test cho apb_inter cua Lattice (interconnect APB 2x2).

`ifndef LATTICE_APB_INTER_TESTS_SV
`define LATTICE_APB_INTER_TESTS_SV

class lattice_apb_inter_base_test extends apb_base_test;
  `uvm_component_utils(lattice_apb_inter_base_test)

  function new(string name = "lattice_apb_inter_base_test", uvm_component parent);
    super.new(name, parent);
    num_masters = 2; // VIP master tren S00 va S01
    num_slaves  = 3; // 0 = S00 (passive), 1 = M00, 2 = M01
    addr_hi     = 32'h0000_07FF;
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.apb_version = apb_pkg::APB3; // DUT la APB3
  endfunction

  virtual function void setup_interfaces();
    super.setup_interfaces();
    env_cfg.slave_cfg[0].is_active = UVM_PASSIVE;  // quan sat phia master S00
    env_cfg.slave_cfg[1].is_active = UVM_ACTIVE;   // bo nho sau M00, M01
    env_cfg.slave_cfg[2].is_active = UVM_ACTIVE;
  endfunction

  virtual function void setup_address_map();
    env_cfg.set_slave_addr_map(0, 32'h0000_0000, 32'hFFFF_FFFF);
    env_cfg.set_slave_addr_map(1, 32'h0000_0000, 32'h0000_03FF);
    env_cfg.set_slave_addr_map(2, 32'h0000_0400, 32'h0000_07FF);
  endfunction

  // 8 cap ghi + doc lai (tu kiem tra) tu base
  task bank_wr_rd(bit [31:0] base, bit [31:0] pattern);
    for (int i = 0; i < 8; i++) begin
      apb_master_write_read_seq seq = apb_master_write_read_seq::type_id::create($sformatf("wr_rd_%0d", i));
      if (!seq.randomize() with { addr == base + i * 4; data == pattern + i; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
  endtask

  task burst_wr(bit [31:0] base, bit [31:0] pattern);
    apb_master_burst_write_seq seq = apb_master_burst_write_seq::type_id::create("burst_wr");
    if (!seq.randomize() with { start_addr == base; burst_len == 8; data_pattern == pattern; incr_data == 1; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  task burst_rd(bit [31:0] base);
    apb_master_burst_read_seq seq = apb_master_burst_read_seq::type_id::create("burst_rd");
    if (!seq.randomize() with { start_addr == base; burst_len == 8; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  task random_in(bit [31:0] lo, bit [31:0] hi);
    apb_master_random_seq seq = apb_master_random_seq::type_id::create("rand_seq");
    if (!seq.randomize() with { num_trans == 30; addr_lo == lo; addr_hi == hi; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class lattice_apb_inter_m00_test extends lattice_apb_inter_base_test;
  `uvm_component_utils(lattice_apb_inter_m00_test)
  function new(string name = "lattice_apb_inter_m00_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    bank_wr_rd(32'h000, 32'hAAAA_0000);
    #100;
    phase.drop_objection(this);
  endtask
endclass

class lattice_apb_inter_m01_test extends lattice_apb_inter_base_test;
  `uvm_component_utils(lattice_apb_inter_m01_test)
  function new(string name = "lattice_apb_inter_m01_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    bank_wr_rd(32'h400, 32'hBBBB_0000);
    #100;
    phase.drop_objection(this);
  endtask
endclass

class lattice_apb_inter_crossbank_test extends lattice_apb_inter_base_test;
  `uvm_component_utils(lattice_apb_inter_crossbank_test)
  function new(string name = "lattice_apb_inter_crossbank_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    burst_wr(32'h000, 32'h1111_0000);
    burst_wr(32'h400, 32'h2222_0000);
    burst_rd(32'h000);
    burst_rd(32'h400);
    #100;
    phase.drop_objection(this);
  endtask
endclass

class lattice_apb_inter_random_test extends lattice_apb_inter_base_test;
  `uvm_component_utils(lattice_apb_inter_random_test)
  function new(string name = "lattice_apb_inter_random_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    random_in(32'h000, 32'h3FF);
    random_in(32'h400, 32'h7FF);
    #100;
    phase.drop_objection(this);
  endtask
endclass

// Cac test generic cua VIP APB chay tren testbench nay ([addr_lo:addr_hi]
// phu ca hai bo nho)
`include "apb_generic_tests.sv"
`VIP_TEST_ON(lattice_apb_inter_stress_test,     apb_stress_test_m,     lattice_apb_inter_base_test)
`VIP_TEST_ON(lattice_apb_inter_error_resp_test, apb_error_resp_test_m, lattice_apb_inter_base_test)
`VIP_TEST_ON(lattice_apb_inter_back2back_test,  apb_back2back_test_m,  lattice_apb_inter_base_test)

// Truong hop bien: truy cap ngoai ca hai bo nho, tu ca hai master. Default
// slave cua interconnect phai tra PSLVERR; sau do la cac truy cap binh thuong
class lattice_apb_inter_unmapped_test extends lattice_apb_inter_base_test;
  `uvm_component_utils(lattice_apb_inter_unmapped_test)
  function new(string name = "lattice_apb_inter_unmapped_test", uvm_component parent);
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
      apb_master_single_write_seq wr = apb_master_single_write_seq::type_id::create("wr");
      apb_master_single_read_seq  rd = apb_master_single_read_seq::type_id::create("rd");
      if (!wr.randomize() with { addr == 32'h0000_0900 + m * 'h10; chk_resp == 1; exp_resp == APB_SLVERR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(env.master_agt[m].sequencer);
      if (!rd.randomize() with { addr == 32'h0000_0904 + m * 'h10; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(env.master_agt[m].sequencer);
    end
    begin
      logic [31:0] d;
      write_reg(32'h0000_0010, 32'h600D_0000);
      read_reg(32'h0000_0010, d);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
