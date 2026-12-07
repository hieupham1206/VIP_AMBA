`ifndef AHB_FEATURE_TESTS_SV
`define AHB_FEATURE_TESTS_SV

// Burst constrained-random co chu ky BUSY
//   mac dinh           : slave RTL chuan (ahb_slave_mem)
//   +VIP_SLAVE_ACTIVE  : VIP slave active voi 0-3 wait state ngau nhien
// Ket qua phu thuoc seed (-sv_seed); regression chay test nay voi nhieu seed.
class ahb_random_burst_test extends ahb_base_test;
  `uvm_component_utils(ahb_random_burst_test)

  function new(string name = "ahb_random_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    if ($test$plusargs("VIP_SLAVE_ACTIVE")) begin
      env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
      env_cfg.slave_cfg[0].max_resp_delay = 3;
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_random_burst_seq seq = ahb_random_burst_seq::type_id::create("seq");
    phase.raise_objection(this);
    #50ns;
    // 120 burst, khoang IDLE 0-8 chu ky giua cac burst
    if (!seq.randomize() with { num_bursts == 120; max_idle == 8; })
      `uvm_fatal("TEST", "Randomization failed")
    seq.start(master_sqr());
    if (seq.n_busy == 0)
      `uvm_error("TEST", "The random sequence produced no BUSY cycle")
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Vi pham giao thuc phia master, tiem qua ahb_master_driver_cb.
// Moi vi pham tiem vao phai duoc protocol checker / SVA bao.
class ahb_inject_cb extends ahb_master_driver_cb;
  `uvm_object_utils(ahb_inject_cb)
  int unsigned n_items;

  function new(string name = "ahb_inject_cb");
    super.new(name);
  endfunction

  // item 3: dia chi khong can; item 10: beat SEQ co HSIZE khac;
  // item 20: doi dia chi trong luc slave chen wait state.
  // Item 3 va 20 la beat SEQ, nen dia chi sai cua chung cung vi pham BURST_ADDR_SEQ.
  virtual task pre_send(ahb_master_driver driver, ahb_seq_item item);
    n_items++;
    if (n_items == 3)                               item.inject = AHB_INJ_UNALIGNED;
    if (n_items == 10 && item.trans == AHB_SEQ)     item.inject = AHB_INJ_SIZE_CHANGE_IN_BURST;
    if (n_items == 20)                              item.inject = AHB_INJ_ADDR_CHANGE_IN_WAIT;
  endtask
endclass

class ahb_cb_err_inj_test extends ahb_base_test;
  `uvm_component_utils(ahb_cb_err_inj_test)

  ahb_inject_cb cb;

  function new(string name = "ahb_cb_err_inj_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "ALIGNMENT,BURST_HSIZE_CONST,ADDR_STABLE,BURST_ADDR_SEQ");
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    // moi transfer co it nhat mot wait state, de lenh doi dia chi roi dung vao pha dang bi dung
    env_cfg.slave_cfg[0].min_resp_delay = 1;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    cb = ahb_inject_cb::type_id::create("cb");
    uvm_callbacks#(ahb_master_driver, ahb_master_driver_cb)::add(env.master_agt[0].driver, cb);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_master_incr_burst_seq burst_seq;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 6; i++) begin
      burst_seq = ahb_master_incr_burst_seq::type_id::create($sformatf("burst_%0d", i));
      if (!burst_seq.randomize() with { length == 4; start_addr == 32'h0000_3000 + i * 32'h40; write_type == AHB_WRITE; })
        `uvm_error("TEST", "Randomization failed")
      burst_seq.start(master_sqr());
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Register layer UVM tren AHB (ahb_reg_adapter), dich la bo nho cua VIP slave
// voi wait state ngau nhien: kiem tra gia tri reset, bit bash, ghi/doc lai
// ngau nhien co kiem tra mirror.
`include "../../common/vip_test_reg_block.svh"

class ahb_ral_test extends ahb_base_test;
  `uvm_component_utils(ahb_ral_test)

  vip_test_reg_block model;

  function new(string name = "ahb_ral_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  // ahb_base_test tao adapter va predictor tuong minh (mirror di theo
  // cac transfer ma monitor master thay)
  virtual function uvm_reg_block create_regmodel();
    model = vip_test_reg_block::type_id::create("model");
    model.build('h200);
    return model;
  endfunction

  virtual task run_phase(uvm_phase phase);
    vip_ral_suite_seq suite = vip_ral_suite_seq::type_id::create("suite");
    phase.raise_objection(this);
    #50ns;
    suite.model = model;
    suite.start(null);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass
// Reset bus giua luc dang co traffic (chay voi +VIP_RESET_AT=<ns>; testbench
// tao xung reset o thoi diem do). Ba VIP cung co test nay:
//   pha 1: traffic ngau nhien trong cua so A, bi reset cat ngang; driver
//          master tra lai cac item dang do (aborted = 1), monitor bo cac
//          transfer dang chay, slave active khoi dong lai
//   pha 2: sau reset, ghi va doc lai trong cua so B, scoreboard
//          kiem tra
// Test fail neu khong thay reset, khong co item nao bi abort, hoac
// scoreboard khong kiem tra duoc lenh doc nao sau reset.
class ahb_reset_test extends ahb_base_test;
  `uvm_component_utils(ahb_reset_test)

  bit          saw_reset;
  int unsigned matches_before;

  function new(string name = "ahb_reset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_random_burst_seq pre = ahb_random_burst_seq::type_id::create("pre");
    virtual ahb_if vif = env_cfg.master_cfg[0].vif;
    phase.raise_objection(this);
    if (!$test$plusargs("VIP_RESET_AT")) `uvm_fatal("RESET_TEST", "run with +VIP_RESET_AT=<ns>")
    fork
      begin @(negedge vif.HRESETn); saw_reset = 1; end
    join_none
    // pha 1: cua so A (0x000-0x1FF), du dai de keo qua luc reset
    pre.bases = '{32'h0000_0000};
    if (!pre.randomize() with { num_bursts == 80; })
      `uvm_fatal("RESET_TEST", "Randomization failed")
    pre.start(master_sqr());
    wait (vif.HRESETn === 1'b1);
    // pha 2: cua so B (0x800-0x83F)
    matches_before = env.scoreboard.match_count;
    for (int i = 0; i < 16; i++) begin
      write_reg(32'h800 + 4 * i, 32'h5EED_0000 + i);
      send_read(32'h800 + 4 * i);
    end
    #200ns;
    phase.drop_objection(this);
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!saw_reset) `uvm_error("RESET_TEST", "No bus reset was seen")
    if (env.master_agt[0].driver.n_aborted == 0) `uvm_error("RESET_TEST", "The reset did not interrupt any transfer")
    if (env.scoreboard.match_count < matches_before + 16)
      `uvm_error("RESET_TEST", $sformatf("Only %0d reads checked after the reset", env.scoreboard.match_count - matches_before))
    `uvm_info("RESET_TEST", $sformatf("items aborted by the reset: %0d, reads checked after it: %0d",
              env.master_agt[0].driver.n_aborted, env.scoreboard.match_count - matches_before), UVM_LOW)
  endfunction
endclass : ahb_reset_test

// Response do sequence cua slave chon (giong apb_vip_slave_error_test):
// slave active lay resp / resp_delay cua tung transfer tu ahb_slave_error_seq;
// scoreboard phai bao cac loi tiem vao.
class ahb_slave_seq_test extends ahb_base_test;
  `uvm_component_utils(ahb_slave_seq_test)

  function new(string name = "ahb_slave_seq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "AHB_SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_slave_error_seq s_seq = ahb_slave_error_seq::type_id::create("s_seq");
    phase.raise_objection(this);
    #50ns;
    s_seq.error_rate = 30;
    s_seq.max_delay  = 5;
    s_seq.num_resp   = 40;
    fork
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_none
    for (int i = 0; i < 20; i++) begin
      write_reg(32'h2000 + 4 * i, $urandom());
      send_read(32'h2000 + 4 * i);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_slave_seq_test

// Transfer locked (HMASTLOCK), dung ahb_burst_seq:
//   - read-modify-write mot word: doc locked roi ghi locked
//   - burst locked co dinh do dai va khong dinh do dai, co chu ky BUSY
//   - transfer khong locked ngay sau chuoi locked: master phai chen
//     mot IDLE (HMASTLOCK_IDLE_AFTER, chay o strict mode de thieu IDLE
//     la loi)
// Scoreboard kiem tra du lieu, con gia tri doc cua RMW thi kiem tra o day.
class ahb_locked_test extends ahb_base_test;
  `uvm_component_utils(ahb_locked_test)

  function new(string name = "ahb_locked_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 8; i++) begin
      bit [31:0]    a = 32'h0000_0600 + 64 * i;
      ahb_burst_seq init, rd, wr, burst, plain;
      // gia tri ban dau, khong locked
      init = ahb_burst_seq::type_id::create($sformatf("init_%0d", i));
      init.data_bytes = env_cfg.data_width / 8;
      if (!init.randomize() with { start_addr == a; burst == AHB_SINGLE; size == AHB_SIZE_32;
                                   direction == AHB_WRITE; lock == 0; })
        `uvm_fatal("LOCK_TEST", "Randomization failed")
      init.start(env.master_agt[0].sequencer);
      // read-modify-write locked
      rd = ahb_burst_seq::type_id::create($sformatf("rd_%0d", i));
      rd.data_bytes = env_cfg.data_width / 8;
      if (!rd.randomize() with { start_addr == a; burst == AHB_SINGLE; size == AHB_SIZE_32;
                                 direction == AHB_READ; lock == 1; })
        `uvm_fatal("LOCK_TEST", "Randomization failed")
      rd.start(env.master_agt[0].sequencer);
      if (rd.rdata[0][31:0] !== init.wdata[0][31:0])
        `uvm_error("LOCK_TEST", $sformatf("Locked read at 0x%0h: 0x%08h, written 0x%08h", a, rd.rdata[0][31:0], init.wdata[0][31:0]))
      wr = ahb_burst_seq::type_id::create($sformatf("wr_%0d", i));
      wr.data_bytes = env_cfg.data_width / 8;
      if (!wr.randomize() with { start_addr == a; burst == AHB_SINGLE; size == AHB_SIZE_32;
                                 direction == AHB_WRITE; lock == 1; wdata[0] == rd.rdata[0] + 1; })
        `uvm_fatal("LOCK_TEST", "Randomization failed")
      wr.start(env.master_agt[0].sequencer);
      // burst locked (co dinh do dai hoac INCR), roi mot burst khong locked ngay sau
      burst = ahb_burst_seq::type_id::create($sformatf("burst_%0d", i));
      burst.data_bytes    = env_cfg.data_width / 8;
      // collect_rdata == 0: tra ve ngay, de burst khong locked theo sat khong co khoang trong
      if (!burst.randomize() with { start_addr == a + 16; lock == 1; max_busy == 2; collect_rdata == 0;
                                    burst inside {AHB_INCR, AHB_INCR4, AHB_WRAP4}; size == AHB_SIZE_32;
                                    num_beats inside {[2:4]}; })
        `uvm_fatal("LOCK_TEST", "Randomization failed")
      burst.start(env.master_agt[0].sequencer);
      plain = ahb_burst_seq::type_id::create($sformatf("plain_%0d", i));
      plain.data_bytes = env_cfg.data_width / 8;
      if (!plain.randomize() with { start_addr == a + 32; lock == 0; burst == AHB_INCR4; size == AHB_SIZE_32;
                                    direction == AHB_READ; })
        `uvm_fatal("LOCK_TEST", "Randomization failed")
      plain.start(env.master_agt[0].sequencer);
    end
    #200ns;
    phase.drop_objection(this);
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.master_agt[0].driver.n_locked == 0) `uvm_error("LOCK_TEST", "No locked transfer was issued")
    if (env.master_agt[0].driver.n_idle_after_lock == 0)
      `uvm_error("LOCK_TEST", "No unlocked transfer directly followed a locked sequence (IDLE insertion not exercised)")
    if (env.master_agt[0].driver.n_busy_cycles == 0) `uvm_error("LOCK_TEST", "No BUSY cycle inside a locked burst")
    `uvm_info("LOCK_TEST", $sformatf("locked transfers: %0d, IDLE inserted after a locked sequence: %0d, BUSY cycles: %0d",
              env.master_agt[0].driver.n_locked, env.master_agt[0].driver.n_idle_after_lock,
              env.master_agt[0].driver.n_busy_cycles), UVM_LOW)
  endfunction
endclass : ahb_locked_test

// Vi pham giao thuc phia slave, tiem qua ahb_slave_driver_cb:
//   transfer 3 (ghi): ERROR chi mot chu ky -> ERROR_CYCLE1; scoreboard
//   bao ERROR (expect_okay_resp)
//   transfer 6 (doc word da ghi): HRDATA = X -> NO_X_HRDATA va scoreboard
//   bao lech du lieu
class ahb_slave_inject_cb extends ahb_slave_driver_cb;
  `uvm_object_utils(ahb_slave_inject_cb)
  int unsigned n;
  function new(string name = "ahb_slave_inject_cb");
    super.new(name);
  endfunction
  virtual task pre_respond(ahb_slave_driver driver, ahb_seq_item rsp);
    n++;
    if (n == 3) rsp.inject = AHB_INJ_SLV_ERROR_ONE_CYCLE;
    if (n == 6) rsp.inject = AHB_INJ_SLV_RDATA_X;
  endtask
endclass

class ahb_slave_cb_err_inj_test extends ahb_base_test;
  `uvm_component_utils(ahb_slave_cb_err_inj_test)
  ahb_slave_inject_cb cb;

  function new(string name = "ahb_slave_cb_err_inj_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "ERROR_CYCLE1,AHB_SCB_RESP,NO_X_HRDATA,SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    cb = ahb_slave_inject_cb::type_id::create("cb");
    uvm_callbacks#(ahb_slave_driver, ahb_slave_driver_cb)::add(env.slave_agt[0].driver, cb);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 6; i++) begin
      write_reg(32'h0000_0A00 + 4 * i, 32'hC0DE_0000 + i);
      send_read(32'h0000_0A00 + 4 * i);
    end
    #200ns;
    phase.drop_objection(this);
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.slave_agt[0].driver.n_injected != 2)
      `uvm_error("SLV_INJ", $sformatf("%0d slave-side violations injected, 2 expected", env.slave_agt[0].driver.n_injected))
  endfunction
endclass : ahb_slave_cb_err_inj_test

`endif
