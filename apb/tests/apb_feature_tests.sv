// Vi pham giao thuc phia master, tiem qua apb_master_driver_cb.

`ifndef APB_FEATURE_TESTS_SV
`define APB_FEATURE_TESTS_SV

class apb_inject_cb extends apb_master_driver_cb;
  `uvm_object_utils(apb_inject_cb)
  int unsigned n_items;

  function new(string name = "apb_inject_cb");
    super.new(name);
  endfunction

  virtual task pre_send(apb_master_driver driver, apb_seq_item item);
    n_items++;
    case (n_items)
      3:  begin                                       // ghi: IDLE -> ACCESS
            item.inject      = APB_INJ_NO_SETUP;
            item.delay = 1;
          end
      6:  item.inject = APB_INJ_ADDR_CHANGE_IN_WAIT;  // doc
      9:  item.inject = APB_INJ_ABORT;                // ghi
      10: item.delay = 4;                       // de slave xu ly xong transfer bi bo do
      12: item.inject = APB_INJ_STRB_ON_READ;         // doc
    endcase
  endtask
endclass

class apb_vip_cb_err_inj_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_cb_err_inj_test)

  apb_inject_cb cb;

  function new(string name = "apb_vip_cb_err_inj_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect",
      "PENABLE_SETUP_DEASSERT,PADDR_STABLE_IN_ACCESS,TRANSFER_ABORTED,PSTRB_READ_ZERO");
    super.build_phase(phase);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    env_cfg.slave_cfg[0].min_resp_delay = 2;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
    cb = apb_inject_cb::type_id::create("cb");
    uvm_callbacks#(apb_master_driver, apb_master_driver_cb)::add(env.master_agt[0].driver, cb);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [APB_MAX_DATA_WIDTH-1:0] rdata;
    phase.raise_objection(this);
    #50;
    for (int i = 0; i < 8; i++) begin
      write_reg(32'h40 * i, 32'hA500_0000 + i);
      read_reg(32'h40 * i, rdata);
    end
    #200;
    phase.drop_objection(this);
  endtask
endclass : apb_vip_cb_err_inj_test

// Register layer UVM tren APB (apb_reg_adapter), dich la bo nho cua VIP slave:
// kiem tra gia tri reset, bit bash, ghi/doc lai ngau nhien co kiem tra mirror.
`include "../../common/vip_test_reg_block.svh"

class apb_vip_ral_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_ral_test)

  vip_test_reg_block model;

  function new(string name = "apb_vip_ral_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  // apb_base_test tao adapter va predictor tuong minh (mirror di theo
  // cac transfer ma monitor master thay)
  virtual function uvm_reg_block create_regmodel();
    model = vip_test_reg_block::type_id::create("model");
    model.build('h100);
    return model;
  endfunction

  virtual task run_phase(uvm_phase phase);
    vip_ral_suite_seq suite = vip_ral_suite_seq::type_id::create("suite");
    phase.raise_objection(this);
    #50;
    suite.model = model;
    suite.start(null);
    #100;
    phase.drop_objection(this);
  endtask
endclass : apb_vip_ral_test
// Reset bus giua luc dang co traffic (chay voi +VIP_RESET_AT=<ns>; testbench
// tao xung reset o thoi diem do). Ba VIP cung co test nay:
//   pha 1: traffic ngau nhien trong cua so A, bi reset cat ngang; driver
//          master tra lai cac item dang do (aborted = 1), monitor bo cac
//          transfer dang chay, slave active khoi dong lai
//   pha 2: sau reset, ghi va doc lai trong cua so B, scoreboard
//          kiem tra
// Test fail neu khong thay reset, khong co item nao bi abort, hoac
// scoreboard khong kiem tra duoc lenh doc nao sau reset.
class apb_vip_reset_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_reset_test)

  bit          saw_reset;
  int unsigned matches_before;

  function new(string name = "apb_vip_reset_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_random_seq pre;
    virtual apb_if vif = env_cfg.master_cfg[0].vif;
    phase.raise_objection(this);
    if (!$test$plusargs("VIP_RESET_AT")) `uvm_fatal("RESET_TEST", "run with +VIP_RESET_AT=<ns>")
    fork
      begin @(negedge vif.PRESETn); saw_reset = 1; end
    join_none
    // pha 1: cua so A (0x000-0x3FF), du dai de keo qua luc reset
    pre = apb_master_random_seq::type_id::create("pre");
    if (!pre.randomize() with { num_trans == 300; addr_lo == 0; addr_hi == 32'h3FF; })
      `uvm_fatal("RESET_TEST", "randomization failed")
    pre.start(master_sqr());
    wait (vif.PRESETn === 1'b1);
    // pha 2: cua so B (0x800-0x83F)
    matches_before = env.scoreboard.match_count;
    for (int i = 0; i < 16; i++) begin
      logic [APB_MAX_DATA_WIDTH-1:0] rdata;
      write_reg(32'h800 + 4 * i, 32'h5EED_0000 + i);
      read_reg(32'h800 + 4 * i, rdata);
    end
    #200;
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
endclass : apb_vip_reset_test

// Vi pham giao thuc phia slave, tiem qua apb_slave_driver_cb
// (strict mode: cac rule PSLVERR la khuyen nghi cua IHI 0024):
//   transfer 3 (ghi): PSLVERR CAO trong luc wait state
//   transfer 6 (doc word da ghi): PRDATA = X; checker bao
//   NO_X_PRDATA va scoreboard bao X tren du lieu doc
class apb_slave_inject_cb extends apb_slave_driver_cb;
  `uvm_object_utils(apb_slave_inject_cb)
  int unsigned n;
  function new(string name = "apb_slave_inject_cb");
    super.new(name);
  endfunction
  virtual task pre_respond(apb_slave_driver driver, apb_seq_item rsp);
    n++;
    if (n == 3) begin rsp.inject = APB_INJ_SLV_PSLVERR_IN_WAIT; rsp.resp_delay = 2; end
    if (n == 6) rsp.inject = APB_INJ_SLV_RDATA_X;
  endtask
endclass

class apb_vip_slave_cb_err_inj_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_slave_cb_err_inj_test)
  apb_slave_inject_cb cb;

  function new(string name = "apb_vip_slave_cb_err_inj_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PSLVERR_BEFORE_PREADY,PSLVERR_OUTSIDE_ACCESS,NO_X_PRDATA,apb_scoreboard");
    uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
    super.build_phase(phase);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    cb = apb_slave_inject_cb::type_id::create("cb");
    uvm_callbacks#(apb_slave_driver, apb_slave_driver_cb)::add(env.slave_agt[0].driver, cb);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50;
    for (int i = 0; i < 6; i++) begin
      logic [APB_MAX_DATA_WIDTH-1:0] rdata;
      write_reg(32'h40 * i, 32'h5A00_0000 + i);
      read_reg(32'h40 * i, rdata);
    end
    #200;
    phase.drop_objection(this);
  endtask

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.slave_agt[0].driver.n_injected != 2)
      `uvm_error("SLV_INJ", $sformatf("%0d slave-side violations injected, 2 expected", env.slave_agt[0].driver.n_injected))
  endfunction
endclass : apb_vip_slave_cb_err_inj_test

`endif
