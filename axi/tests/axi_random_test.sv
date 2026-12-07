`ifndef AXI_RANDOM_TEST_SV
`define AXI_RANDOM_TEST_SV

// Traffic AXI4 constrained-random (axi_random_burst_seq): burst FIXED / INCR (toi
// 64 beat) / WRAP, transfer narrow va khong can, ID va thuoc tinh ngau nhien,
// nhieu transaction outstanding. Tren tb_vip (VIP slave) slave con tra loi
// khong theo thu tu, xen ke du lieu doc va master giu back-pressure B / R.
// Ket qua phu thuoc seed: regression chay test nay voi
// nhieu seed.
class axi_random_test extends axi_base_test;
  `uvm_component_utils(axi_random_test)

  bit [31:0]   base   = 32'h0001_0000;
  int unsigned window = 1024;

  function new(string name = "axi_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void configure_env();
    if (!use_rtl_dut) begin
      env_cfg.slave_cfg[0].enable_ooo_response     = 1;
      env_cfg.slave_cfg[0].enable_read_interleave  = 1;
      env_cfg.slave_cfg[0].max_resp_delay          = 6;
      env_cfg.master_cfg[0].bready_backpressure_pct = 15;
      env_cfg.master_cfg[0].rready_backpressure_pct = 15;
    end
    env_cfg.master_cfg[0].max_outstanding_wr = 8;
    env_cfg.master_cfg[0].max_outstanding_rd = 8;
  endfunction

  task run_phase(uvm_phase phase);
    axi_random_burst_seq seq = axi_random_burst_seq::type_id::create("seq");
    phase.raise_objection(this);
    // burst INCR toi 64 beat, QoS / REGION / PROT / CACHE ngau nhien
    if (!seq.randomize() with { num_txn == 150; base == local::base; window == local::window;
                                max_len == 63; random_attr == 1; })
      `uvm_fatal("TEST", "Randomization failed")
    seq.start(master_sqr());
    #500ns;
    phase.drop_objection(this);
  endtask
endclass

// Cung traffic do trong 4KB cuoi cua khong gian dia chi
class axi_random_top_test extends axi_random_test;
  `uvm_component_utils(axi_random_top_test)

  function new(string name = "axi_random_top_test", uvm_component parent = null);
    super.new(name, parent);
    base   = 32'hFFFF_F000;
    window = 4096;
  endfunction
endclass

`endif
