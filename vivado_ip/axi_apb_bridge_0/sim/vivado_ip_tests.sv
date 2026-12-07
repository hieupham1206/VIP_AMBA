// Cac test cho bridge AXI4-Lite sang APB3 cua Vivado (4 APB slave).
`ifndef VIVADO_AXI2APB_TESTS_SV
`define VIVADO_AXI2APB_TESTS_SV
class vivado_axi2apb_base_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_axi2apb_base_test)
  apb_env     apb_e;
  apb_env_cfg apb_cfg;
  function new(string name = "vivado_axi2apb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_topology();
    super.configure_topology();
    env_cfg.protocol = AXI4_LITE;
    env_cfg.id_width = 0;
  endfunction

  virtual function void configure_env();
    env_cfg.has_scoreboard = 1;   // mo hinh tham chieu phia AXI master
    env_cfg.scb_pairing    = 0;   // khong co AXI slave phia sau bridge
    rand_partial_strb      = 0;   // APB3: khong co PSTRB, lenh ghi nao cung ghi ca word
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_cfg = apb_env_cfg::type_id::create("apb_cfg");
    apb_cfg.apb_version    = apb_pkg::APB3;   // C_M_APB_PROTOCOL = apb3 (khong co PSTRB / PPROT)
    apb_cfg.num_masters    = 0;
    apb_cfg.num_slaves     = 1;
    apb_cfg.has_scoreboard = 0;
    apb_cfg.configure();
    apb_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", apb_cfg.slave_cfg[0].vif))
      `uvm_fatal("NO_VIF", "apb_vif not found")
    configure_apb();
    uvm_config_db#(apb_env_cfg)::set(this, "apb_e", "cfg", apb_cfg);
    apb_e = apb_env::type_id::create("apb_e", this);
  endfunction

  virtual function void configure_apb();
  endfunction
endclass

class vivado_axi2apb_smoke_test extends vivado_axi2apb_base_test;
  `uvm_component_utils(vivado_axi2apb_smoke_test)
  function new(string name = "vivado_axi2apb_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    for (int i = 0; i < 4; i++) begin
      write_reg(32'h0000_1000 + 4 * i, 32'hDEAD_0000 + i);
      check_reg(32'h0000_1000 + 4 * i, 32'hDEAD_0000 + i);
    end
  endtask
endclass

class vivado_axi2apb_rw_test extends vivado_axi2apb_base_test;
  `uvm_component_utils(vivado_axi2apb_rw_test)
  function new(string name = "vivado_axi2apb_rw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual task body();
    bit [31:0] a, d;
    for (int i = 0; i < 40; i++) begin
      a = {$urandom_range(32'h3FFF, 0), 2'b00};
      d = $urandom;
      write_reg(a, d);
      check_reg(a, d);
    end
  endtask
endclass

class vivado_axi2apb_slverr_test extends vivado_axi2apb_base_test;
  `uvm_component_utils(vivado_axi2apb_slverr_test)
  function new(string name = "vivado_axi2apb_slverr_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_apb();
    apb_cfg.slave_cfg[0].err_inject_pct = 100;   // moi transfer APB deu ket thuc bang PSLVERR
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction
  virtual task body();
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
    if (!wr.randomize() with { addr == 32'h0000_0200; len == 0; size == 2; chk_resp == 1; exp_resp == AXI_RESP_SLVERR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    if (!rd.randomize() with { addr == 32'h0000_0200; len == 0; size == 2; chk_resp == 1; exp_resp == AXI_RESP_SLVERR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
  endtask
endclass

class vivado_axi2apb_wait_test extends vivado_axi2apb_base_test;
  `uvm_component_utils(vivado_axi2apb_wait_test)
  function new(string name = "vivado_axi2apb_wait_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_apb();
    apb_cfg.slave_cfg[0].min_resp_delay = 0;
    apb_cfg.slave_cfg[0].max_resp_delay = 5;   // 0-5 wait state PREADY
  endfunction
  virtual task body();
    bit [31:0] a, d;
    for (int i = 0; i < 30; i++) begin
      a = {$urandom_range(32'h3FFF, 0), 2'b00};
      d = $urandom;
      write_reg(a, d);
      check_reg(a, d);
    end
  endtask
endclass

`VIP_TEST_ON(vivado_axi2apb_rand_test,       axi_rand_test_m,       vivado_axi2apb_base_test)
`VIP_TEST_ON(vivado_axi2apb_error_resp_test, axi_error_resp_test_m, vivado_axi2apb_base_test)
`VIP_TEST_ON(vivado_axi2apb_stress_test,     axi_stress_test_m,     vivado_axi2apb_base_test)
`endif
