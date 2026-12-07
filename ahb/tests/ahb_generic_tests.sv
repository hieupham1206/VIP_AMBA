// Cac test generic cua VIP AHB.

`ifndef AHB_GENERIC_TESTS_SV
`define AHB_GENERIC_TESTS_SV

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

// Lop co so cua cac test generic (mixin tren ahb_base_test bat ky): run_phase raise
// objection quanh body()
class ahb_generic_test_m #(type BASE = ahb_base_test) extends BASE;
  `uvm_component_param_utils(ahb_generic_test_m #(BASE))
  function new(string name = "ahb_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
  endtask

  // ahb_random_burst_seq chay dong thoi tren moi master active. Moi master
  // duoc mot phan rieng cua moi cua so bo nho (cua so / so master active),
  // nen cac master tranh nhau bus va slave nhung du lieu ghi cua
  // tung master van tach biet
  virtual task random_bursts(int unsigned bursts, int unsigned window, int unsigned busy_pct,
                             int unsigned max_busy, int unsigned max_idle);
    int unsigned nm = 0, k = 0;
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) nm++;
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) begin
      automatic int unsigned m = i, part = k++;
      fork begin
        ahb_random_burst_seq seq = ahb_random_burst_seq::type_id::create($sformatf("rand_seq_%0d", m));
        bit [31:0] win[$], b[$];
        if (mem_windows.size()) win = mem_windows; else win = '{addr_lo & ~32'h3FF};
        foreach (win[w]) b.push_back(win[w] + part * (window / nm));
        seq.bases = b;
        seq.max_bytes = max_xfer_bytes;
        seq.min_bytes = min_xfer_bytes;
        if (!seq.randomize() with { num_bursts == bursts; window == local::window / nm; busy_pct == local::busy_pct;
                                    max_busy == local::max_busy; max_idle == local::max_idle; })
          `uvm_fatal(get_type_name(), "randomization failed")
        seq.start(master_sqr(m));
      end join_none
    end
    wait fork;
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, get_type_name());
    #50ns;
    body();
    #200ns;
    phase.drop_objection(this, get_type_name());
  endtask
endclass

class ahb_generic_test extends ahb_generic_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_generic_test)
  function new(string name = "ahb_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_smoke_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_smoke_test_m #(BASE))
  function new(string name = "ahb_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    ahb_master_write_read_seq seq = ahb_master_write_read_seq::type_id::create("wr_rd");
    if (!seq.randomize() with { addr == local::addr_lo; data == 32'hA5A5_5A5A; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class ahb_smoke_test extends ahb_smoke_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_smoke_test)
  function new(string name = "ahb_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_rand_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_rand_test_m #(BASE))
  function new(string name = "ahb_rand_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 60;
  endfunction

  virtual task body();
    random_bursts(num_trans, 512, 30, 2, 0);
  endtask
endclass

class ahb_rand_test extends ahb_rand_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_rand_test)
  function new(string name = "ahb_rand_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_addr_sweep_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_addr_sweep_test_m #(BASE))
  function new(string name = "ahb_addr_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    ahb_master_addr_sweep_seq seq = ahb_master_addr_sweep_seq::type_id::create("sweep");
    bit [31:0] last = (addr_hi - addr_lo < 32'hFF) ? addr_hi : addr_lo + 32'hFC;
    if (!seq.randomize() with { start_addr == local::addr_lo; end_addr == last; check == 1; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class ahb_addr_sweep_test extends ahb_addr_sweep_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_addr_sweep_test)
  function new(string name = "ahb_addr_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_stress_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_stress_test_m #(BASE))
  function new(string name = "ahb_stress_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 400;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_max_delay", 3);
    super.build_phase(phase);
  endfunction

  virtual task body();
    random_bursts(num_trans, 1024, 30, 3, 2);
  endtask
endclass

class ahb_stress_test extends ahb_stress_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_stress_test)
  function new(string name = "ahb_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_error_resp_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_error_resp_test_m #(BASE))
  function new(string name = "ahb_error_resp_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 150;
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
    random_bursts(num_trans, 1024, 30, 2, 0);
  endtask
endclass

class ahb_error_resp_test extends ahb_error_resp_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_error_resp_test)
  function new(string name = "ahb_error_resp_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class ahb_regression_test_m #(type BASE = ahb_base_test) extends ahb_generic_test_m #(BASE);
  `uvm_component_param_utils(ahb_regression_test_m #(BASE))
  function new(string name = "ahb_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    ahb_regression_vseq vseq = ahb_regression_vseq::type_id::create("vseq");
    vseq.base = addr_lo & ~32'h3FF;
    vseq.start(env.vsqr);
  endtask
endclass

class ahb_regression_test extends ahb_regression_test_m #(ahb_base_test);
  `uvm_component_utils(ahb_regression_test)
  function new(string name = "ahb_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

`endif
