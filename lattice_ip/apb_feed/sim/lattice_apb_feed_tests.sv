// Cac test cho apb_feed cua Lattice (dia chi 10 bit).

`ifndef LATTICE_APB_FEED_TESTS_SV
`define LATTICE_APB_FEED_TESTS_SV

class lattice_apb_feed_base_test extends apb_base_test;
  `uvm_component_utils(lattice_apb_feed_base_test)

  // VIP slave phia sau DUT duoc tb_top khai bao ("apb_slave_if_0"),
  // nen cac test generic cua VIP APB (apb_addr_sweep_test, ...) chay tren
  // testbench nay khong can sua gi
  function new(string name = "lattice_apb_feed_base_test", uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

// Ghi + doc lai (tu kiem tra) qua feedthrough
class lattice_apb_feed_basic_test extends lattice_apb_feed_base_test;
  `uvm_component_utils(lattice_apb_feed_basic_test)

  function new(string name = "lattice_apb_feed_basic_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] addr[3] = '{32'h000, 32'h004, 32'h010};
    bit [31:0] data[3] = '{32'hDEAD_BEEF, 32'hCAFE_BABE, 32'h1234_5678};
    phase.raise_objection(this);
    foreach (addr[i]) begin
      apb_master_write_read_seq seq = apb_master_write_read_seq::type_id::create($sformatf("wr_rd_%0d", i));
      if (!seq.randomize() with { addr == local::addr[i]; data == local::data[i]; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
    #100;
    phase.drop_objection(this);
  endtask
endclass

// 16 lenh ghi roi 16 lenh doc (test generic apb_burst_test, giu ten theo bo test)
class lattice_apb_feed_burst_test extends lattice_apb_feed_base_test;
  `uvm_component_utils(lattice_apb_feed_burst_test)

  function new(string name = "lattice_apb_feed_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_burst_write_seq wr = apb_master_burst_write_seq::type_id::create("burst_wr");
    apb_master_burst_read_seq  rd = apb_master_burst_read_seq::type_id::create("burst_rd");
    phase.raise_objection(this);
    if (!wr.randomize() with { start_addr == 0; burst_len == 16; data_pattern == 1; incr_data == 1; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    if (!rd.randomize() with { start_addr == 0; burst_len == 16; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
    #100;
    phase.drop_objection(this);
  endtask
endclass

// 50 transfer ngau nhien trong vung dia chi 10 bit
class lattice_apb_feed_random_test extends lattice_apb_feed_base_test;
  `uvm_component_utils(lattice_apb_feed_random_test)

  function new(string name = "lattice_apb_feed_random_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_random_seq seq = apb_master_random_seq::type_id::create("rand_seq");
    phase.raise_objection(this);
    if (!seq.randomize() with { num_trans == 50; addr_lo == 0; addr_hi == 32'h3FF; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
    #100;
    phase.drop_objection(this);
  endtask
endclass

`endif
