// Cac test cho AXI MMU cua Vivado (mot vung 64 KB tai 0).
`ifndef VIVADO_MMU_TESTS_SV
`define VIVADO_MMU_TESTS_SV
class vivado_mmu_decerr_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_mmu_decerr_test)
  function new(string name = "vivado_mmu_decerr_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    env.scoreboard.expect_okay_resp = 0;   // o day DECERR la cau tra loi mong doi
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.master_cfg[0].bready_backpressure_pct = 40;
    env_cfg.master_cfg[0].rready_backpressure_pct = 40;
    env_cfg.master_cfg[0].wvalid_gap_pct          = 30;
  endfunction

  virtual task body();
    axi_master_write_seq      wr;
    axi_master_read_seq       rd;
    axi_master_write_read_seq ok;
    bit [31:0] outside[3] = '{32'h0001_0000, 32'h0010_0040, 32'h8000_0000};
    int unsigned lens[3]  = '{0, 3, 15};
    // trong vung: truy cap binh thuong
    ok = axi_master_write_read_seq::type_id::create("ok");
    if (!ok.randomize() with { addr == 32'h0000_FFF0; len == 3; size == 2; burst == AXI_BURST_INCR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    ok.start(master_sqr());
    // ngoai vung: MMU tra DECERR, khong co gi tren bus slave
    foreach (outside[i]) foreach (lens[j]) begin
      bit [31:0] a = outside[i];
      int unsigned l = lens[j];
      wr = axi_master_write_seq::type_id::create("wr");
      if (!wr.randomize() with { addr == a; len == l; size == 2; burst == AXI_BURST_INCR;
                                 chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(master_sqr());
      rd = axi_master_read_seq::type_id::create("rd");
      if (!rd.randomize() with { addr == a; len == l; size == 2; burst == AXI_BURST_INCR;
                                 chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(master_sqr());
    end
    // trong va ngoai vung cung luc
    fork
      begin
        axi_random_burst_seq in_seq = axi_random_burst_seq::type_id::create("inside");
        if (!in_seq.randomize() with { num_txn == 60; base == 32'h0000_2000; window == 1024; num_ids == 1; })
          `uvm_fatal(get_type_name(), "randomization failed")
        in_seq.start(master_sqr());
      end
      begin
        axi_random_burst_seq out_seq = axi_random_burst_seq::type_id::create("outside");
        if (!out_seq.randomize() with { num_txn == 30; base == 32'h0002_0000; window == 1024; num_ids == 1; })
          `uvm_fatal(get_type_name(), "randomization failed")
        out_seq.start(master_sqr());
      end
    join
  endtask
endclass
`endif
