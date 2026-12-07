// Cac test cho AHB_APB_BRIDGE cua M. Shalan.

`ifndef AHB_TO_APB_TESTS_SV
`define AHB_TO_APB_TESTS_SV

class ahb_to_apb_base_test extends ahb_base_test;
  `uvm_component_utils(ahb_to_apb_base_test)

  bit [31:0] regs[4] = '{32'h04, 32'h08, 32'h10, 32'h14};   // DIR, OUT, TR_TYPE, TR_LVL0

  apb_env_cfg apb_cfg;
  apb_env     apb_e;

  function new(string name = "ahb_to_apb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // Phia APB cua bridge: monitor passive va protocol checker (cong APB3)
    apb_cfg = apb_env_cfg::type_id::create("apb_cfg");
    apb_cfg.configure(1, 0);
    apb_cfg.apb_version      = APB3;
    apb_cfg.has_scoreboard   = 0;
    apb_cfg.has_coverage     = 0;
    apb_cfg.has_perf_monitor = 0;
    apb_cfg.master_cfg[0].is_active = UVM_PASSIVE;
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif_bridge", apb_cfg.master_cfg[0].vif))
      `uvm_error("TEST", "Cannot find apb_vif_bridge for the APB environment")
    uvm_config_db#(apb_env_cfg)::set(this, "apb_e", "cfg", apb_cfg);
    apb_e = apb_env::type_id::create("apb_e", this);
  endfunction
endclass : ahb_to_apb_base_test

// TEST 1: ghi va doc lai bon thanh ghi GPIO qua bridge
class ahb_to_apb_basic_test extends ahb_to_apb_base_test;
  `uvm_component_utils(ahb_to_apb_basic_test)
  function new(string name = "ahb_to_apb_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] data[4] = '{32'hFFFF_FFFF, 32'hA5A5_5A5A, 32'h1234_5678, 32'hCAFE_BABE};
    phase.raise_objection(this);
    #50ns;
    foreach (regs[i]) begin
      write_reg(regs[i], data[i]);
      send_read(regs[i]);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_to_apb_basic_test

// TEST 2: bon lenh ghi lien tiep, roi bon lenh doc lien tiep
class ahb_to_apb_pipelined_test extends ahb_to_apb_base_test;
  `uvm_component_utils(ahb_to_apb_pipelined_test)
  function new(string name = "ahb_to_apb_pipelined_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    foreach (regs[i]) write_reg(regs[i], 32'h1111_1111 * (i + 1));
    foreach (regs[i]) send_read(regs[i]);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_to_apb_pipelined_test

// TEST 3: 10 cap ghi / doc lai ngau nhien tren bon thanh ghi, co wait state APB
class ahb_to_apb_random_test extends ahb_to_apb_base_test;
  `uvm_component_utils(ahb_to_apb_random_test)
  function new(string name = "ahb_to_apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    uvm_config_db#(int unsigned)::set(null, "", "apb_max_wait", 3);   // wait state APB 0..3
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 10; i++) begin
      bit [31:0] a = regs[$urandom_range(0, 3)];
      write_reg(a, $urandom());
      send_read(a);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_to_apb_random_test

// Test bat loi: cung traffic do voi slave co PREADY cao
// ngoai ACCESS phase (IHI 0024C chi dinh nghia PREADY trong ACCESS).
// Bridge tinh HREADYOUT cho chu ky ACCESS tu PREADY lay mau o chu ky
// SETUP (HREADY_next = PREADY khi nstate = ST_ACCESS), nen no ket thuc
// transfer AHB trong khi transfer APB van dang o wait state: du lieu doc
// lay tu bus truoc khi slave lai, va address phase AHB tiep theo
// duoc nhan khi HREADYOUT dang thap
class ahb_to_apb_ready_idle_test extends ahb_to_apb_random_test;
  `uvm_component_utils(ahb_to_apb_ready_idle_test)
  function new(string name = "ahb_to_apb_ready_idle_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH,PWDATA_STABLE_IN_ACCESS,PADDR_STABLE_IN_ACCESS");
    super.build_phase(phase);
    uvm_config_db#(bit)::set(null, "", "apb_ready_idle", 1'b1);
  endfunction
endclass : ahb_to_apb_ready_idle_test

`endif // AHB_TO_APB_TESTS_SV
