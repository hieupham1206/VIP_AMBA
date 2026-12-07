`ifndef AHB_ERR_INJ_TEST_SV
`define AHB_ERR_INJ_TEST_SV

// Test tiem loi AHB: VIP slave active tra ERROR hai chu ky cho khoang 20%
// so transfer (0-2 wait state). Scoreboard phai bao cac response ERROR nay;
// protocol checker van bat (ERROR dung chuan va viec master huy bang IDLE
// deu hop le).
class ahb_err_inj_test extends ahb_base_test;
  `uvm_component_utils(ahb_err_inj_test)

  function new(string name = "ahb_err_inj_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "AHB_SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].err_inject_pct = 20;
    env_cfg.slave_cfg[0].min_resp_delay = 0;
    env_cfg.slave_cfg[0].max_resp_delay = 2;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 20; i++) write_reg(32'h0000_1000 + i*4, $urandom());
    for (int i = 0; i < 20; i++) send_read(32'h0000_1000 + i*4);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

`endif // AHB_ERR_INJ_TEST_SV
