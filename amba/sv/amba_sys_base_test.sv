// Test co so cua cac test he AMBA.

`ifndef AMBA_SYS_BASE_TEST_SV
`define AMBA_SYS_BASE_TEST_SV

class amba_sys_base_test extends uvm_test;
  `uvm_component_utils(amba_sys_base_test)

  amba_sys_cfg cfg;
  amba_sys_env env;
  int unsigned drain_ns = 2000;   // sau stimulus, truoc khi ket thuc test

  function new(string name = "amba_sys_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();     endfunction
  virtual function void configure_system(); endfunction
  virtual function void add_checkers();     endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = amba_sys_cfg::type_id::create("cfg");
    build_system();
    if (cfg.ports.size() == 0)
      `uvm_fatal(get_type_name(), "build_system() declared no port")
    void'($value$plusargs("AMBA_NUM_TRANS=%d", cfg.num_trans));
    void'($value$plusargs("AMBA_DRAIN_NS=%d", drain_ns));
    configure_system();
    uvm_config_db#(amba_sys_cfg)::set(this, "env", "cfg", cfg);
    env = amba_sys_env::type_id::create("env", this);
    add_checkers();
  endfunction

  virtual task run_traffic();
    amba_sys_traffic_vseq vseq = amba_sys_traffic_vseq::type_id::create("traffic");
    vseq.start(env.vsqr);
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    run_traffic();
    #(drain_ns * 1ns);
    phase.drop_objection(this);
  endtask
endclass : amba_sys_base_test

`endif // AMBA_SYS_BASE_TEST_SV
