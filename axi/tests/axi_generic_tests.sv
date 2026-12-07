// Cac test generic cua VIP AXI.

`ifndef AXI_GENERIC_TESTS_SV
`define AXI_GENERIC_TESTS_SV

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

// Lop co so cua cac test generic (mixin tren axi_base_test bat ky): run_phase raise
// objection quanh body()
class axi_generic_test_m #(type BASE = axi_base_test) extends BASE;
  `uvm_component_param_utils(axi_generic_test_m #(BASE))
  function new(string name = "axi_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
  endtask

  // axi_random_burst_seq voi cac knob transfer cua base test
  function axi_random_burst_seq random_seq(string name);
    random_seq = axi_random_burst_seq::type_id::create(name);
    random_seq.narrow_en = rand_narrow;
    random_seq.full_strb = !rand_partial_strb;
  endfunction

  // axi_random_burst_seq chay dong thoi tren moi master active. Moi master
  // duoc mot phan rieng cua moi cua so bo nho (mem_windows, mac dinh la block
  // 4KB chua addr_lo; moi phan = cua so / so master active), nen cac master
  // tranh nhau interconnect va slave nhung du lieu ghi cua tung master van
  // tach biet
  virtual task random_bursts(int unsigned n, int unsigned window, int unsigned max_len, bit attr,
                             bit wraps, bit fixeds);
    int unsigned nm = 0, k = 0, ids = bus_ids();
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) nm++;
    foreach (env_cfg.master_cfg[i]) if (env_cfg.master_cfg[i].is_active == UVM_ACTIVE) begin
      automatic int unsigned m = i, part = k++;
      fork begin
        axi_random_burst_seq seq = random_seq($sformatf("rand_seq_%0d", m));
        bit [31:0] win[$];
        if (mem_windows.size()) win = mem_windows; else win = '{addr_lo & ~32'hFFF};
        foreach (win[w]) seq.bases.push_back(win[w] + part * (window / nm));
        if (!seq.randomize() with { num_txn == n; base == (win[0] & ~32'hFFF); window == local::window / nm;
                                    max_len == local::max_len; num_ids == ids; random_attr == attr;
                                    wrap_en == (wraps && rand_wrap); fixed_en == (fixeds && rand_fixed); })
          `uvm_fatal(get_type_name(), "randomization failed")
        seq.start(master_sqr(m));
      end join_none
    end
    wait fork;
  endtask

  // so ID transaction ma bus mang duoc (toi da 16)
  function int unsigned bus_ids();
    return (env_cfg.id_width >= 4) ? 16 : (1 << env_cfg.id_width);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this, get_type_name());
    body();
    #500ns;
    phase.drop_objection(this, get_type_name());
  endtask
endclass

class axi_generic_test extends axi_generic_test_m #(axi_base_test);
  `uvm_component_utils(axi_generic_test)
  function new(string name = "axi_generic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class axi_smoke_test_m #(type BASE = axi_base_test) extends axi_generic_test_m #(BASE);
  `uvm_component_param_utils(axi_smoke_test_m #(BASE))
  function new(string name = "axi_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("wr_rd");
    if (!seq.randomize() with { addr == local::addr_lo; len == 0; data[0] == 32'hA5A5_5A5A; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
    seq = axi_master_write_read_seq::type_id::create("wr_rd4");
    if (!seq.randomize() with { addr == local::addr_lo + 'h10; len == 3; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask
endclass

class axi_smoke_test extends axi_smoke_test_m #(axi_base_test);
  `uvm_component_utils(axi_smoke_test)
  function new(string name = "axi_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class axi_rand_test_m #(type BASE = axi_base_test) extends axi_generic_test_m #(BASE);
  `uvm_component_param_utils(axi_rand_test_m #(BASE))
  function new(string name = "axi_rand_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 60;
  endfunction

  virtual task body();
    random_bursts(num_trans, 1024, 15, 0, 1, 1);
  endtask
endclass

class axi_rand_test extends axi_rand_test_m #(axi_base_test);
  `uvm_component_utils(axi_rand_test)
  function new(string name = "axi_rand_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class axi_regression_test_m #(type BASE = axi_base_test) extends axi_generic_test_m #(BASE);
  `uvm_component_param_utils(axi_regression_test_m #(BASE))
  function new(string name = "axi_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    axi_regression_vseq vseq = axi_regression_vseq::type_id::create("vseq");
    vseq.base = addr_lo & ~32'hFFF;
    vseq.start(env.vsqr);
  endtask
endclass

class axi_regression_test extends axi_regression_test_m #(axi_base_test);
  `uvm_component_utils(axi_regression_test)
  function new(string name = "axi_regression_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

// Traffic nang de dong coverage cho thiet ke kieu bo nho: chay vseq regression,
// roi num_trans burst constrained-random (FIXED / INCR / WRAP, moi size,
// INCR bat dau khong can, toi 64 beat, 16 ID, AxCACHE / AxPROT / AxQOS /
// AxREGION ngau nhien, nhieu outstanding) trong block 4KB chua addr_lo,
// BREADY / RREADY bi ha o 10% so chu ky, moi lan 1-16 chu ky
// (response phai doi trong khi request moi van duoc phat), co khoang WVALID
// truoc 20% so beat ghi. Moi VIP slave active cua testbench tra loi sau
// 0-4 chu ky, khong theo thu tu giua cac ID, xen ke du lieu doc
// (tru khi rand_interleave = 0), va
// giu WREADY thap truoc 30% so beat ghi.
// axi_error_resp_test: burst ngau nhien, VIP slave active tra SLVERR cho 20%
// so transaction (response loi la mong doi).
class axi_stress_test_m #(type BASE = axi_base_test) extends axi_generic_test_m #(BASE);
  `uvm_component_param_utils(axi_stress_test_m #(BASE))
  bit wrap_en = 1, fixed_en = 1;   // cac loai burst thiet ke ho tro (test con dat)
  bit run_vseq = 1;                // chay vseq regression truoc (trong do co burst WRAP4 va
                                   // transfer narrow / khong can: chi chay khi thiet ke
                                   // nhan moi loai transfer, xem cac knob rand_*)
  function new(string name = "axi_stress_test", uvm_component parent = null);
    super.new(name, parent);
    num_trans = 400;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_max_delay", 4);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_reorder", rand_interleave ? 2 : 1);
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_wready_bp", 30);
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    foreach (env_cfg.master_cfg[i]) begin
      env_cfg.master_cfg[i].bready_backpressure_pct = 10;   // moi lan READY thap keo dai 1-16 chu ky
      env_cfg.master_cfg[i].rready_backpressure_pct = 10;
      env_cfg.master_cfg[i].ready_stall_max         = 16;
      env_cfg.master_cfg[i].wvalid_gap_pct          = 20;
      env_cfg.master_cfg[i].w_after_aw_pct          = 30;
      env_cfg.master_cfg[i].ready_after_valid_pct   = 30;
    end
  endfunction

  virtual task body();
    axi_regression_vseq vseq = axi_regression_vseq::type_id::create("vseq");
    vseq.base = addr_lo & ~32'hFFF;
    if (run_vseq && rand_narrow && rand_partial_strb && rand_wrap && rand_fixed) vseq.start(env.vsqr);
    random_bursts(num_trans, 4096, 63, 1, wrap_en, fixed_en);
  endtask
endclass

class axi_stress_test extends axi_stress_test_m #(axi_base_test);
  `uvm_component_utils(axi_stress_test)
  function new(string name = "axi_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

class axi_error_resp_test_m #(type BASE = axi_base_test) extends axi_generic_test_m #(BASE);
  `uvm_component_param_utils(axi_error_resp_test_m #(BASE))
  function new(string name = "axi_error_resp_test", uvm_component parent = null);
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
    random_bursts(num_trans, 1024, 15, 0, 1, 1);
  endtask
endclass

class axi_error_resp_test extends axi_error_resp_test_m #(axi_base_test);
  `uvm_component_utils(axi_error_resp_test)
  function new(string name = "axi_error_resp_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

`endif
