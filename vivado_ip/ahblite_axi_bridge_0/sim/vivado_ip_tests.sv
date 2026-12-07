// Cac test cho bridge AHB-Lite sang AXI4 cua Vivado.
`ifndef VIVADO_AHB2AXI_TESTS_SV
`define VIVADO_AHB2AXI_TESTS_SV
`include "ahb_generic_tests.sv"
class vivado_ahb2axi_base_test extends ahb_base_test;
  `uvm_component_utils(vivado_ahb2axi_base_test)
  axi_env     axi_e;
  axi_env_cfg axi_cfg;
  function new(string name = "vivado_ahb2axi_base_test", uvm_component parent = null);
    super.new(name, parent);
    min_xfer_bytes = 4;   // sinh ra khong ho tro transfer narrow
  endfunction

  virtual function void configure_env();
    env_cfg.has_scoreboard = 1;   // mo hinh tham chieu phia AHB master (khong co AHB slave)
    // master chay het burst sau ERROR (IHI 0033A 5.1.3)
    env_cfg.master_cfg[0].continue_after_error = 1;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    axi_cfg = axi_env_cfg::type_id::create("axi_cfg");
    axi_cfg.id_width = 4;
    axi_cfg.has_scoreboard = 0;
    axi_cfg.configure(0, 1);
    axi_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif", axi_cfg.slave_cfg[0].vif))
      `uvm_fatal("NO_VIF", "axi_vif not found")
    configure_axi();
    uvm_config_db#(axi_env_cfg)::set(this, "axi_e", "cfg", axi_cfg);
    axi_e = axi_env::type_id::create("axi_e", this);
  endfunction

  virtual function void configure_axi();
  endfunction

  virtual task body();
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, get_type_name());
    #100ns;
    body();
    #300ns;
    phase.drop_objection(this, get_type_name());
  endtask
endclass

class vivado_ahb2axi_smoke_test extends vivado_ahb2axi_base_test;
  `uvm_component_utils(vivado_ahb2axi_smoke_test)
  function new(string name = "vivado_ahb2axi_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    write_reg(32'h0000_1000, 32'hCAFE_F00D);
    check_reg(32'h0000_1000, 32'hCAFE_F00D);
  endtask
endclass

class vivado_ahb2axi_rw_test extends vivado_ahb2axi_base_test;
  `uvm_component_utils(vivado_ahb2axi_rw_test)
  function new(string name = "vivado_ahb2axi_rw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    for (int i = 0; i < 40; i++) begin
      ahb_master_write_read_seq seq = ahb_master_write_read_seq::type_id::create("wr_rd");
      if (!seq.randomize() with { addr inside {[32'h2000 : 32'h2FFF]}; size inside {AHB_SIZE_8, AHB_SIZE_16, AHB_SIZE_32};
                                  addr % (1 << size) == 0; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
  endtask
endclass

class vivado_ahb2axi_burst_test extends vivado_ahb2axi_base_test;
  `uvm_component_utils(vivado_ahb2axi_burst_test)
  function new(string name = "vivado_ahb2axi_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    ahb_burst_e kinds[7] = '{AHB_INCR4, AHB_INCR8, AHB_INCR16, AHB_WRAP4, AHB_WRAP8, AHB_WRAP16, AHB_INCR};
    foreach (kinds[k]) begin
      ahb_burst_seq wr = ahb_burst_seq::type_id::create("wr");
      ahb_burst_seq rd = ahb_burst_seq::type_id::create("rd");
      bit [31:0] a = 32'h4000 + k * 'h100 + ((kinds[k] inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16}) ? 'h8 : 0);
      if (!wr.randomize() with { start_addr == a; burst == kinds[k]; size == AHB_SIZE_32; direction == AHB_WRITE;
                                 num_beats == 5; max_busy == 1; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(master_sqr());
      if (!rd.randomize() with { start_addr == a; burst == kinds[k]; size == AHB_SIZE_32; direction == AHB_READ;
                                 num_beats == 5; max_busy == 0; collect_rdata == 1; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(master_sqr());
      foreach (wr.wdata[i])
        if (rd.rdata[i][31:0] !== wr.wdata[i][31:0])
          `uvm_error(get_type_name(), $sformatf("%s at 0x%0h beat %0d: read 0x%08h, written 0x%08h",
                     kinds[k].name(), a, i, rd.rdata[i][31:0], wr.wdata[i][31:0]))
    end
  endtask
endclass

class vivado_ahb2axi_err_test extends vivado_ahb2axi_base_test;
  `uvm_component_utils(vivado_ahb2axi_err_test)
  function new(string name = "vivado_ahb2axi_err_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_axi();
    axi_cfg.slave_cfg[0].err_inject_pct = 100;   // moi response AXI deu la SLVERR
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction
  virtual task body();
    ahb_master_single_read_seq rd = ahb_master_single_read_seq::type_id::create("rd");
    if (!rd.randomize() with { addr == 32'h0000_0500; size == AHB_SIZE_32; chk_resp == 1; exp_resp == AHB_ERROR; exp_mask == 0; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
  endtask
endclass

class vivado_ahb2axi_narrow_test extends vivado_ahb2axi_base_test;
  `uvm_component_utils(vivado_ahb2axi_narrow_test)
  function new(string name = "vivado_ahb2axi_narrow_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "WSTRB_ACTIVE_LANES,SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction
  virtual task body();
    for (int off = 1; off < 4; off++) begin
      write_reg(32'h0000_0800 + 4 * off, 32'h1122_3344);
      write_reg(32'h0000_0800 + 4 * off + off, 32'hAA << (8 * off), AHB_SIZE_8);
      send_read(32'h0000_0800 + 4 * off);
    end
  endtask
endclass

`VIP_TEST_ON(vivado_ahb2axi_rand_test,       ahb_rand_test_m,       vivado_ahb2axi_base_test)
`VIP_TEST_ON(vivado_ahb2axi_stress_test,     ahb_stress_test_m,     vivado_ahb2axi_base_test)
`VIP_TEST_ON(vivado_ahb2axi_error_resp_test, ahb_error_resp_test_m, vivado_ahb2axi_base_test)
`endif
