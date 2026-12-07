// Cac test generic cua VIP APB.

`ifndef APB_GENERIC_TESTS_SV
`define APB_GENERIC_TESTS_SV

// VIP_TEST_ON(NAME, MIXIN, BASE): chay test generic MIXIN tren base test
// cua mot testbench (BASE extend <p>_base_test va mo ta testbench:
// topology, address map, cac environment sau bridge), dang ky voi ten NAME
`ifndef VIP_TEST_ON
`define VIP_TEST_ON(NAME, MIXIN, BASE) \
class NAME extends MIXIN #(BASE); \
  `uvm_component_utils(NAME) \
  function new(string name = `"NAME`", uvm_component parent = null); \
    super.new(name, parent); \
  endfunction \
endclass
`endif

// Lop co so cua cac test generic (mixin tren apb_base_test bat ky): run_phase raise
// objection quanh body()
class apb_generic_test_m #(type BASE = apb_base_test) extends BASE;
  `uvm_component_param_utils(apb_generic_test_m #(BASE))

  function new(string name = "apb_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
  endtask

  // apb_master_random_seq chay dong thoi tren moi master active, moi master
  // trong cac block 64 byte rieng cua [addr_lo:addr_hi] (cac master tranh nhau
  // slave, du lieu ghi cua tung master van tach biet)
  virtual task random_transfers(int unsigned n, int unsigned max_delay);
    int unsigned nm = 0, k = 0;
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) nm++;
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) begin
      automatic int unsigned m = i, part = k++;
      fork begin
        apb_master_random_seq seq = apb_master_random_seq::type_id::create($sformatf("rand_seq_%0d", m));
        seq.part  = part;
        seq.parts = nm;
        if (!seq.randomize() with { num_trans == n; addr_lo == local::addr_lo; addr_hi == local::addr_hi; max_delay == local::max_delay; })
          `uvm_fatal(get_type_name(), "randomization failed")
        seq.start(env.master_agt[m].sequencer);
      end join_none
    end
    wait fork;
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, get_type_name());
    body();
    #100;
    phase.drop_objection(this, get_type_name());
  endtask
endclass

class apb_generic_test extends apb_generic_test_m #(apb_base_test);
  `uvm_component_utils(apb_generic_test)
  function new(string name = "apb_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class apb_sanity_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_sanity_test_m #(BASE))
  function new(string name = "apb_sanity_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    apb_master_write_read_seq seq = apb_master_write_read_seq::type_id::create("wr_rd_seq");
    if (!seq.randomize() with { addr == local::addr_lo; data == 32'hA5A5_5A5A; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class apb_sanity_test extends apb_sanity_test_m #(apb_base_test);
  `uvm_component_utils(apb_sanity_test)
  function new(string name = "apb_sanity_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_sanity_test

class apb_burst_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_burst_test_m #(BASE))
  function new(string name = "apb_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    apb_master_burst_write_seq wr = apb_master_burst_write_seq::type_id::create("burst_wr");
    apb_master_burst_read_seq  rd = apb_master_burst_read_seq::type_id::create("burst_rd");
    if (!wr.randomize() with { start_addr == local::addr_lo; burst_len == 16; data_pattern == 1; incr_data == 1; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    if (!rd.randomize() with { start_addr == local::addr_lo; burst_len == 16; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
  endtask
endclass

class apb_burst_test extends apb_burst_test_m #(apb_base_test);
  `uvm_component_utils(apb_burst_test)
  function new(string name = "apb_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_burst_test

class apb_random_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_random_test_m #(BASE))
  function new(string name = "apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    random_transfers(num_trans, 15);
  endtask
endclass

class apb_random_test extends apb_random_test_m #(apb_base_test);
  `uvm_component_utils(apb_random_test)
  function new(string name = "apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_random_test

class apb_back2back_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_back2back_test_m #(BASE))
  function new(string name = "apb_back2back_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    apb_master_back2back_seq seq = apb_master_back2back_seq::type_id::create("b2b_seq");
    if (!seq.randomize() with { start_addr == local::addr_lo; num_trans == 20; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class apb_back2back_test extends apb_back2back_test_m #(apb_base_test);
  `uvm_component_utils(apb_back2back_test)
  function new(string name = "apb_back2back_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_back2back_test

class apb_addr_sweep_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_addr_sweep_test_m #(BASE))
  function new(string name = "apb_addr_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    apb_master_addr_sweep_seq seq = apb_master_addr_sweep_seq::type_id::create("sweep_seq");
    bit [APB_MAX_ADDR_WIDTH-1:0] last = (addr_hi - addr_lo < 32'hFF) ? addr_hi : addr_lo + 32'hFF;
    if (!seq.randomize() with { start_addr == local::addr_lo; end_addr == last; check == 1; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class apb_addr_sweep_test extends apb_addr_sweep_test_m #(apb_base_test);
  `uvm_component_utils(apb_addr_sweep_test)
  function new(string name = "apb_addr_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_addr_sweep_test

class apb_regression_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_regression_test_m #(BASE))
  function new(string name = "apb_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    apb_regression_vseq vseq = apb_regression_vseq::type_id::create("reg_vseq");
    vseq.start(env.vsqr);
  endtask
endclass

class apb_regression_test extends apb_regression_test_m #(apb_base_test);
  `uvm_component_utils(apb_regression_test)
  function new(string name = "apb_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_regression_test

class apb_stress_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_stress_test_m #(BASE))
  function new(string name = "apb_stress_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 400;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_max_delay", 3);
    super.build_phase(phase);
  endfunction

  virtual task body();
    apb_master_back2back_seq b2b = apb_master_back2back_seq::type_id::create("b2b_seq");
    random_transfers(num_trans, 1);
    if (!b2b.randomize() with { start_addr == local::addr_lo; num_trans == 40; })
      `uvm_fatal(get_type_name(), "randomization failed")
    b2b.start(master_sqr());
  endtask
endclass

class apb_stress_test extends apb_stress_test_m #(apb_base_test);
  `uvm_component_utils(apb_stress_test)
  function new(string name = "apb_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_stress_test

class apb_error_resp_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_error_resp_test_m #(BASE))
  function new(string name = "apb_error_resp_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 200;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_max_delay", 2);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_err_pct", 20);
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction

  virtual task body();
    random_transfers(num_trans, 1);
  endtask
endclass

class apb_error_resp_test extends apb_error_resp_test_m #(apb_base_test);
  `uvm_component_utils(apb_error_resp_test)
  function new(string name = "apb_error_resp_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_error_resp_test

// VIP master <-> VIP slave active (khong co RTL; tb_top ngat DUT ra)
class apb_active_slave_test_m #(type BASE = apb_base_test) extends apb_generic_test_m #(BASE);
  `uvm_component_param_utils(apb_active_slave_test_m #(BASE))
  function new(string name = "apb_active_slave_test", uvm_component parent = null);
    super.new(name, parent);
    vip_slave_active = 1;
  endfunction

  virtual task body();
    apb_master_write_read_seq  wr_rd = apb_master_write_read_seq::type_id::create("wr_rd_seq");
    apb_master_burst_write_seq b_wr  = apb_master_burst_write_seq::type_id::create("b_wr");
    apb_master_burst_read_seq  b_rd  = apb_master_burst_read_seq::type_id::create("b_rd");

    `uvm_info(get_type_name(), "--- Phase 1: Single Write and Read back ---", UVM_LOW)
    if (!wr_rd.randomize() with { addr == 32'h100; data == 32'hCAFE_BABE; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr_rd.start(master_sqr());

    `uvm_info(get_type_name(), "--- Phase 2: Burst Write and Burst Read back ---", UVM_LOW)
    if (!b_wr.randomize() with { start_addr == 32'h200; burst_len == 8; data_pattern == 32'h1234_0000; })
      `uvm_fatal(get_type_name(), "randomization failed")
    b_wr.start(master_sqr());
    if (!b_rd.randomize() with { start_addr == 32'h200; burst_len == 8; })
      `uvm_fatal(get_type_name(), "randomization failed")
    b_rd.start(master_sqr());
  endtask
endclass

class apb_active_slave_test extends apb_active_slave_test_m #(apb_base_test);
  `uvm_component_utils(apb_active_slave_test)
  function new(string name = "apb_active_slave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass : apb_active_slave_test

`endif // APB_GENERIC_TESTS_SV
