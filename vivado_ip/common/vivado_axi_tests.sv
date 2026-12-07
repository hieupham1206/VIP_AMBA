// Cac test dung chung cho cac IP AXI cua Vivado.
`ifndef VIVADO_AXI_TESTS_SV
`define VIVADO_AXI_TESTS_SV
`include "axi_base_test.sv"
`include "axi_generic_tests.sv"

class vivado_axi_base_test extends axi_base_test;
  `uvm_component_utils(vivado_axi_base_test)

  int unsigned n_slaves = 1;
  int unsigned no_id    = 1;
  int unsigned scb      = 1;
  int unsigned m_width  = 0;
  int unsigned s_width  = 0;
  bit [31:0]   bases[$];

  function new(string name = "vivado_axi_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    void'(uvm_config_db#(int unsigned)::get(this, "", "viv_n_slaves", n_slaves));
    void'(uvm_config_db#(int unsigned)::get(this, "", "viv_no_id", no_id));
    void'(uvm_config_db#(int unsigned)::get(this, "", "viv_scb", scb));
    void'(uvm_config_db#(int unsigned)::get(this, "", "viv_m_width", m_width));
    void'(uvm_config_db#(int unsigned)::get(this, "", "viv_s_width", s_width));
    for (int i = 0; i < n_slaves; i++) begin
      int unsigned b = 0;
      void'(uvm_config_db#(int unsigned)::get(this, "", $sformatf("viv_base_%0d", i), b));
      bases.push_back(b);
    end
    super.build_phase(phase);
    addr_lo     = bases[0];
    mem_windows = bases;
  endfunction

  virtual function void configure_topology();
    env_cfg.num_masters = 1;
    env_cfg.num_slaves  = n_slaves;
    if (no_id) env_cfg.id_width = 0;
  endfunction

  virtual function void configure_env();
    env_cfg.has_scoreboard = scb;
    if (m_width) env_cfg.master_cfg[0].data_width = m_width;
    if (s_width) foreach (env_cfg.slave_cfg[i]) env_cfg.slave_cfg[i].data_width = s_width;
    if (m_width != s_width) env_cfg.scb_pairing = 0;   // dang burst tren hai bus khac nhau
  endfunction

  virtual task body();
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this, get_type_name());
    #100ns;
    body();
    #500ns;
    phase.drop_objection(this, get_type_name());
  endtask
endclass

class vivado_axi_smoke_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_axi_smoke_test)
  function new(string name = "vivado_axi_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    foreach (bases[i]) begin
      axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("wr_rd");
      if (!seq.randomize() with { addr == local::bases[i] + 'h100; len == 0; data[0] == 32'hA5A5_5A5A + i; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
      seq = axi_master_write_read_seq::type_id::create("wr_rd4");
      if (!seq.randomize() with { addr == local::bases[i] + 'h200; len == 3; size == 2; burst == AXI_BURST_INCR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
  endtask
endclass

class vivado_axi_rw_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_axi_rw_test)
  function new(string name = "vivado_axi_rw_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 40;
  endfunction

  virtual task body();
    for (int n = 0; n < num_trans; n++) begin
      axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("wr_rd");
      bit [31:0] b = bases[$urandom_range(bases.size() - 1)];
      if (!seq.randomize() with { addr inside {[b : b + 32'hF00]}; len <= 15; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
  endtask
endclass

`VIP_TEST_ON(vivado_axi_rand_test,       axi_rand_test_m,       vivado_axi_base_test)
`VIP_TEST_ON(vivado_axi_stress_test,     axi_stress_test_m,     vivado_axi_base_test)
`VIP_TEST_ON(vivado_axi_error_resp_test, axi_error_resp_test_m, vivado_axi_base_test)
`VIP_TEST_ON(vivado_axi_regression_test, axi_regression_test_m, vivado_axi_base_test)

`endif
