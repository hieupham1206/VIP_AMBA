`ifndef AXI_FEATURE_TESTS_SV
`define AXI_FEATURE_TESTS_SV

// Nhieu lenh doc va ghi outstanding (tb_vip, VIP master <-> VIP slave)
//   - master gioi han 6 lenh ghi va 6 lenh doc outstanding
//   - slave tra lenh ghi (B) va lenh doc (R) khong theo thu tu giua cac ID,
//     xen ke du lieu doc va tre response 0-12 chu ky
//   - 32 lenh ghi va 32 lenh doc tren 8 ID phat dong thoi; moi lenh doc
//     tra ve du lieu da ghi vao vung cua no (kiem tra o day va o scoreboard)
class axi_vip_outstanding_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_outstanding_test)
  localparam int N = 32;
  localparam int MAX_OUT = 6;

  function new(string name = "axi_vip_outstanding_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void configure_env();
    env_cfg.slave_cfg[0].enable_ooo_response    = 1;
    env_cfg.slave_cfg[0].enable_read_interleave = 1;
    env_cfg.slave_cfg[0].min_resp_delay         = 0;
    env_cfg.slave_cfg[0].max_resp_delay         = 12;
    env_cfg.master_cfg[0].max_outstanding_wr    = MAX_OUT;
    env_cfg.master_cfg[0].max_outstanding_rd    = MAX_OUT;
    env_cfg.master_cfg[0].bready_backpressure_pct = 20;
    env_cfg.master_cfg[0].rready_backpressure_pct = 20;
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < N; i++) begin
      automatic int k = i;
      fork begin
        axi_resp_e r;
        wr_burst(32'h8000 + 32'h40 * k, k % 8, 32'hB000_0000 + (k << 8), r);
      end join_none
    end
    wait fork;
    for (int i = 0; i < N; i++) begin
      automatic int k = i;
      fork begin
        axi_resp_e r;
        logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
        rd_burst(32'h8000 + 32'h40 * k, k % 8, r, d);
        if (d.size() != 4 || d[0] != (32'hB000_0000 + (k << 8)))
          `uvm_error("OUTSTANDING_TEST", $sformatf("Read %0d returned wrong data/beat count (beats=%0d)", k, d.size()))
      end join_none
    end
    wait fork;
    #500ns;
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.perf_mon.max_outstanding_wr < 2 || env.perf_mon.max_outstanding_wr > MAX_OUT)
      `uvm_error("OUTSTANDING_TEST", $sformatf("Max outstanding writes = %0d, expected 2..%0d", env.perf_mon.max_outstanding_wr, MAX_OUT))
    if (env.perf_mon.max_outstanding_rd < 2 || env.perf_mon.max_outstanding_rd > MAX_OUT)
      `uvm_error("OUTSTANDING_TEST", $sformatf("Max outstanding reads = %0d, expected 2..%0d", env.perf_mon.max_outstanding_rd, MAX_OUT))
    if (env.slave_agt[0].driver.n_ooo_b_completions == 0)
      `uvm_error("OUTSTANDING_TEST", "No write response was returned out of order")
    if (env.slave_agt[0].driver.n_ooo_completions == 0)
      `uvm_error("OUTSTANDING_TEST", "No read was completed out of order")
  endfunction
endclass

// Register layer UVM tren AXI (axi_reg_adapter, truy cap mot beat),
// dich la bo nho cua VIP slave voi do tre response ngau nhien:
// kiem tra gia tri reset, bit bash, ghi/doc lai ngau nhien co kiem tra mirror.
`include "../../common/vip_test_reg_block.svh"

class axi_vip_ral_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_ral_test)

  vip_test_reg_block model;

  function new(string name = "axi_vip_ral_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void configure_env();
    env_cfg.slave_cfg[0].max_resp_delay = 3;
  endfunction

  // axi_base_test tao adapter va predictor tuong minh (mirror di theo
  // cac transfer ma monitor master thay)
  virtual function uvm_reg_block create_regmodel();
    model = vip_test_reg_block::type_id::create("model");
    model.build('h300);
    return model;
  endfunction

  task run_phase(uvm_phase phase);
    vip_ral_suite_seq suite = vip_ral_suite_seq::type_id::create("suite");
    phase.raise_objection(this);
    suite.model = model;
    suite.start(null);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Kiem tra am cho register layer: slave lam sai du lieu doc sau
// 40 lenh doc dau tien, nen sequence bit-bash, kiem tra doc lai cua RAL va
// scoreboard deu phai bao loi
class axi_vip_ral_corrupt_test extends axi_vip_ral_test;
  `uvm_component_utils(axi_vip_ral_corrupt_test)

  function new(string name = "axi_vip_ral_corrupt_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "uvm_reg_bit_bash_seq,RAL,SCB_FAIL");
    super.build_phase(phase);
  endfunction

  function void configure_env();
    super.configure_env();
    env_cfg.slave_cfg[0].set_error(AXI_ERR_RDATA_CORRUPT, 40);
  endfunction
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
class axi_vip_reset_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_reset_test)

  bit          saw_reset;
  int unsigned checked_before;

  function new(string name = "axi_vip_reset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void configure_env();
    env_cfg.slave_cfg[0].enable_ooo_response  = 1;
    env_cfg.slave_cfg[0].max_resp_delay       = 4;
    env_cfg.master_cfg[0].max_outstanding_wr  = 4;
    env_cfg.master_cfg[0].max_outstanding_rd  = 4;
  endfunction

  task run_phase(uvm_phase phase);
    axi_random_burst_seq pre = axi_random_burst_seq::type_id::create("pre");
    virtual axi_if vif = env_cfg.master_cfg[0].vif;
    phase.raise_objection(this);
    if (!$test$plusargs("VIP_RESET_AT")) `uvm_fatal("RESET_TEST", "run with +VIP_RESET_AT=<ns>")
    fork
      begin @(negedge vif.aresetn); saw_reset = 1; end
    join_none
    // pha 1: cua so A, du dai de keo qua luc reset
    if (!pre.randomize() with { num_txn == 120; base == 32'h0001_0000; window == 1024; })
      `uvm_fatal("RESET_TEST", "Randomization failed")
    pre.start(master_sqr());
    wait (vif.aresetn === 1'b1);
    // pha 2: cua so B, ghi INCR4 roi doc lai
    checked_before = env.scoreboard.n_beats_checked;
    for (int i = 0; i < 8; i++) begin
      axi_master_write_seq wr = axi_master_write_seq::type_id::create($sformatf("wr_%0d", i));
      axi_master_read_seq  rd = axi_master_read_seq::type_id::create($sformatf("rd_%0d", i));
      if (!wr.randomize() with { addr == 32'h0002_0000 + 64 * i; len == 3; size == 2; burst == AXI_BURST_INCR; })
        `uvm_error("RESET_TEST", "Randomization failed")
      wr.start(master_sqr());
      if (!rd.randomize() with { addr == 32'h0002_0000 + 64 * i; len == 3; size == 2; burst == AXI_BURST_INCR; })
        `uvm_error("RESET_TEST", "Randomization failed")
      rd.start(master_sqr());
    end
    #500ns;
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!saw_reset) `uvm_error("RESET_TEST", "No bus reset was seen")
    if (env.master_agt[0].driver.n_aborted == 0) `uvm_error("RESET_TEST", "The reset did not interrupt any transaction")
    if (env.scoreboard.n_beats_checked < checked_before + 32)
      `uvm_error("RESET_TEST", $sformatf("Only %0d read beats checked after the reset", env.scoreboard.n_beats_checked - checked_before))
    `uvm_info("RESET_TEST", $sformatf("transactions aborted by the reset: %0d, read beats checked after it: %0d",
              env.master_agt[0].driver.n_aborted, env.scoreboard.n_beats_checked - checked_before), UVM_LOW)
  endfunction
endclass : axi_vip_reset_test

// Response do sequence cua slave chon (giong apb_vip_slave_error_test):
// slave active lay resp / resp_delay cua tung transfer tu axi_slave_error_seq;
// scoreboard phai bao cac loi tiem vao.
class axi_vip_slave_seq_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_slave_seq_test)

  function new(string name = "axi_vip_slave_seq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_RESP");
    super.build_phase(phase);
  endfunction

  task run_phase(uvm_phase phase);
    axi_slave_error_seq  s_seq = axi_slave_error_seq::type_id::create("s_seq");
    axi_random_burst_seq m_seq = axi_random_burst_seq::type_id::create("m_seq");
    phase.raise_objection(this);
    s_seq.error_rate = 30;
    s_seq.decerr_pct = 50;
    s_seq.max_delay  = 5;
    s_seq.num_resp   = 100;
    fork
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_none
    if (!m_seq.randomize() with { num_txn == 40; })
      `uvm_fatal("TEST", "Randomization failed")
    m_seq.start(env.vsqr.master_sqr[0]);
    // cac cap doc / ghi exclusive, cung do sequence cua slave tra loi (ke ca loi)
    for (int i = 0; i < 12; i++) begin
      axi_resp_e r;
      logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
      rd_burst(32'h0000_8000 + 32'h40 * i, i, r, d, 3, AXI_LOCK_EXCLUSIVE);
      wr_burst(32'h0000_8000 + 32'h40 * i, i, 32'hE5C0_0000 + i, r, 3, AXI_LOCK_EXCLUSIVE);
    end
    #500ns;
    phase.drop_objection(this);
  endtask
endclass : axi_vip_slave_seq_test

// Environment AXI4-Lite, VIP master toi VIP slave: transaction mot beat ngau
// nhien voi moi gia tri AxPROT va strobe thua / rong, duoc sequence cua slave
// tra OKAY, SLVERR hoac DECERR (AXI4-Lite khong co EXOKAY, B1.1.1).
// Do cg_axi_lite va chay cac rule cua checker AXI4-Lite.
class axi_vip_lite_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_lite_test)

  function new(string name = "axi_vip_lite_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual function void configure_topology();
    super.configure_topology();
    env_cfg.protocol = AXI4_LITE;
    env_cfg.id_width = 0;
  endfunction

  task run_phase(uvm_phase phase);
    axi_slave_error_seq  s_seq = axi_slave_error_seq::type_id::create("s_seq");
    axi_random_burst_seq m_seq = axi_random_burst_seq::type_id::create("m_seq");
    phase.raise_objection(this);
    s_seq.error_rate = 30;
    s_seq.decerr_pct = 50;
    s_seq.max_delay  = 3;
    s_seq.num_resp   = 400;
    fork
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_none
    m_seq.narrow_en = 0;
    m_seq.full_strb = 0;
    if (!m_seq.randomize() with { num_txn == 300; num_ids == 1; random_attr == 1;
                                  wrap_en == 0; fixed_en == 0; max_len == 0; })
      `uvm_fatal("TEST", "Randomization failed")
    m_seq.start(env.vsqr.master_sqr[0]);
    #500ns;
    phase.drop_objection(this);
  endtask
endclass : axi_vip_lite_test

`endif
