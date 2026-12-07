// Cac test cho bridge AXI4 sang AHB-Lite cua Vivado (sinh ra khong ho tro burst narrow).
`ifndef VIVADO_AXI2AHB_TESTS_SV
`define VIVADO_AXI2AHB_TESTS_SV
class vivado_axi2ahb_base_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_axi2ahb_base_test)
  ahb_env     ahb_e;
  ahb_env_cfg ahb_cfg;
  function new(string name = "vivado_axi2ahb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_topology();
    super.configure_topology();
    env_cfg.id_width = 4;
  endfunction

  virtual function void configure_env();
    env_cfg.has_scoreboard = 1;   // mo hinh tham chieu phia AXI master
    env_cfg.scb_pairing    = 0;   // khong co AXI slave phia sau bridge
    rand_narrow            = 0;   // C_S_AXI_SUPPORTS_NARROW_BURST = 0
    rand_partial_strb      = 0;   // AHB-Lite khong co byte strobe
    rand_fixed             = 0;   // test random khong dung burst FIXED
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ahb_cfg = ahb_env_cfg::type_id::create("ahb_cfg");
    ahb_cfg.num_masters    = 0;
    ahb_cfg.num_slaves     = 1;
    ahb_cfg.has_scoreboard = 0;
    ahb_cfg.configure();
    ahb_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
    ahb_cfg.slave_cfg[0].vif_name  = "ahb_vif";
    configure_ahb();
    uvm_config_db#(ahb_env_cfg)::set(this, "ahb_e", "cfg", ahb_cfg);
    ahb_e = ahb_env::type_id::create("ahb_e", this);
  endfunction

  virtual function void configure_ahb();
  endfunction

  task wr_rd(bit [31:0] a, int unsigned l, int unsigned sz, axi_burst_e b);
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("wr_rd");
    if (!seq.randomize() with { addr == a; len == l; size == sz; burst == b; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class vivado_axi2ahb_smoke_test extends vivado_axi2ahb_base_test;
  `uvm_component_utils(vivado_axi2ahb_smoke_test)
  function new(string name = "vivado_axi2ahb_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    wr_rd(32'h0000_1000, 0, 2, AXI_BURST_INCR);
    wr_rd(32'h0000_1010, 3, 2, AXI_BURST_INCR);
    wr_rd(32'h0000_1028, 3, 2, AXI_BURST_WRAP);
  endtask
endclass

class vivado_axi2ahb_rw_test extends vivado_axi2ahb_base_test;
  `uvm_component_utils(vivado_axi2ahb_rw_test)
  function new(string name = "vivado_axi2ahb_rw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    int unsigned wrap_len[4] = '{1, 3, 7, 15};
    for (int i = 0; i < 40; i++) begin
      bit [31:0] a = 32'h0000_2000 + {$urandom_range(32'h3C0, 0), 2'b00};
      if ($urandom_range(1, 0))
        wr_rd(a, $urandom_range(15, 0), 2, AXI_BURST_INCR);
      else
        wr_rd(a, wrap_len[$urandom_range(3, 0)], 2, AXI_BURST_WRAP);
    end
  endtask
endclass

class vivado_axi2ahb_err_test extends vivado_axi2ahb_base_test;
  `uvm_component_utils(vivado_axi2ahb_err_test)
  function new(string name = "vivado_axi2ahb_err_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_ahb();
    ahb_cfg.slave_cfg[0].err_inject_pct = 100;   // moi transfer AHB deu ket thuc bang ERROR
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction
  virtual task body();
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
    if (!wr.randomize() with { addr == 32'h0000_0300; len == 0; size == 2; chk_resp == 1; exp_resp == AXI_RESP_SLVERR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    if (!rd.randomize() with { addr == 32'h0000_0300; len == 0; size == 2; chk_resp == 1; exp_resp == AXI_RESP_SLVERR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
  endtask
endclass
class vivado_axi2ahb_narrow_test extends vivado_axi2ahb_base_test;
  `uvm_component_utils(vivado_axi2ahb_narrow_test)
  function new(string name = "vivado_axi2ahb_narrow_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "axi_master_read_seq");
    super.build_phase(phase);
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;   // buoc doc lai kiem tra cua sequence bao byte bi sai
  endfunction
  virtual task body();
    for (int off = 1; off < 4; off++) wr_rd(32'h0000_3000 + 4 * off + off, 0, 0, AXI_BURST_INCR);
  endtask
endclass

`VIP_TEST_ON(vivado_axi2ahb_rand_test,       axi_rand_test_m,       vivado_axi2ahb_base_test)
`VIP_TEST_ON(vivado_axi2ahb_stress_test,     axi_stress_test_m,     vivado_axi2ahb_base_test)
`VIP_TEST_ON(vivado_axi2ahb_error_resp_test, axi_error_resp_test_m, vivado_axi2ahb_base_test)
`endif
