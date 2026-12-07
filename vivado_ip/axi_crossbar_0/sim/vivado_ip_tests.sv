// Cac test cho AXI crossbar 1x2 cua Vivado (hai cua so 4 KB).
`ifndef VIVADO_CROSSBAR_TESTS_SV
`define VIVADO_CROSSBAR_TESTS_SV
class vivado_xbar_decerr_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_xbar_decerr_test)
  function new(string name = "vivado_xbar_decerr_test", uvm_component parent = null);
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
    bit [31:0] outside[3] = '{32'h0000_1000, 32'h0010_1000, 32'h4000_0000};
    int unsigned lens[3]  = '{0, 3, 15};
    foreach (outside[i]) foreach (lens[j]) begin
      axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
      axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
      if (!wr.randomize() with { addr == outside[i]; len == lens[j]; size == 2; burst == AXI_BURST_INCR;
                                 chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(master_sqr());
      if (!rd.randomize() with { addr == outside[i]; len == lens[j]; size == 2; burst == AXI_BURST_INCR;
                                 chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(master_sqr());
    end
  endtask
endclass
`endif
