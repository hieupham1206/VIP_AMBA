// Test co so cua cac test APB.

`ifndef APB_BASE_TEST_SV
`define APB_BASE_TEST_SV

class apb_base_test extends uvm_test;

  `uvm_component_utils(apb_base_test)

  // Environment
  apb_env env;

  // Cau hinh
  apb_env_cfg env_cfg;

  // Virtual interface
  virtual apb_if vif;

  // Tham so test co the cau hinh
  int unsigned num_masters = 1;
  int unsigned num_slaves  = 1;

  // Che do VIP-VIP: agent slave ACTIVE (tb_top ngat DUT RTL ra).
  // Cung bat duoc bang +VIP_SLAVE_ACTIVE.
  bit vip_slave_active = 0;

  // Cac knob cua test generic
  bit [APB_MAX_ADDR_WIDTH-1:0] addr_lo   = 32'h0000_0000;
  bit [APB_MAX_ADDR_WIDTH-1:0] addr_hi   = 32'h0000_0FFF;
  int unsigned                 num_trans = 100;

  // Register layer (chi tao khi create_regmodel() tra ve mot model)
  uvm_reg_block                    regmodel;
  apb_reg_adapter                  reg_adapter;
  uvm_reg_predictor #(apb_seq_item) reg_predictor;

  // Constructor
  function new(string name = "apb_base_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    void'($value$plusargs("APB_ADDR_LO=%h", addr_lo));
    void'($value$plusargs("APB_ADDR_HI=%h", addr_hi));
    void'($value$plusargs("APB_NUM_TRANS=%d", num_trans));

    // Tao cau hinh environment tu cac gia tri mac dinh chung
    env_cfg = apb_env_cfg::type_id::create("env_cfg");
    configure_env();
    // Do chi phi mo phong: co the bo bot mot so phan cua environment
    if ($test$plusargs("VIP_NO_CHECKER"))    env_cfg.has_checker      = 0;
    if ($test$plusargs("VIP_NO_SCOREBOARD")) env_cfg.has_scoreboard   = 0;
    if ($test$plusargs("VIP_NO_COVERAGE"))   env_cfg.has_coverage     = 0;
    if ($test$plusargs("VIP_NO_PERF"))       env_cfg.has_perf_monitor = 0;

    // Khoi tao cau hinh agent
    env_cfg.configure();

    // Thiet lap ket noi interface
    setup_interfaces();

    // Thiet lap address map
    setup_address_map();

    // Agent slave ACTIVE o che do VIP-VIP
    if (vip_slave_active || $test$plusargs("VIP_SLAVE_ACTIVE"))
      foreach (env_cfg.slave_cfg[i]) env_cfg.slave_cfg[i].is_active = UVM_ACTIVE;

    // Watchdog (env_cfg.watchdog_timeout) duoc bat trong run_phase cua env

    // Dat cau hinh vao config_db cho env va cac component con
    uvm_config_db#(apb_env_cfg)::set(this, "*", "cfg", env_cfg);

    // Tao environment
    env = apb_env::type_id::create("env", this);

    regmodel = create_regmodel();
    if (regmodel != null) begin
      reg_adapter   = apb_reg_adapter::type_id::create("reg_adapter");
      reg_predictor = uvm_reg_predictor#(apb_seq_item)::type_id::create("reg_predictor", this);
    end
  endfunction

  // Connect phase: register model tren master 0, predict tuong minh tu
  // monitor master
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (regmodel != null) begin
      reg_adapter.data_bytes = env_cfg.data_width / 8;
      regmodel.default_map.set_sequencer(env.master_agt[0].sequencer, reg_adapter);
      regmodel.default_map.set_auto_predict(0);
      reg_predictor.map     = regmodel.default_map;
      reg_predictor.adapter = reg_adapter;
      env.master_agt[0].ap.connect(reg_predictor.bus_in);
    end
  endfunction

  // Cau hinh environment (test con override neu can)
  virtual function void configure_env();
    // Gia tri mac dinh da dat san trong apb_env_cfg.
    env_cfg.num_masters = num_masters;
    env_cfg.num_slaves  = num_slaves;
  endfunction

  // Lay interface tu config_db: "apb_if_<i>", neu khong co thi "vif" (do
  // apb_tb_harness dat), roi den "apb_if"
  function virtual apb_if find_vif(int unsigned i);
    virtual apb_if v;
    if (uvm_config_db#(virtual apb_if)::get(this, "", $sformatf("apb_if_%0d", i), v)) return v;
    if (uvm_config_db#(virtual apb_if)::get(this, "", "vif", v)) return v;
    if (uvm_config_db#(virtual apb_if)::get(this, "", "apb_if", v)) return v;
    `uvm_fatal(get_type_name(), $sformatf("Virtual interface 'apb_if_%0d' / 'vif' not found", i))
    return null;
  endfunction

  // Testbench nao dat VIP slave phia sau thiet ke (bridge, feedthrough)
  // thi dang ky bus do voi ten "apb_slave_if_<i>": agent slave i se chay tren do,
  // o che do ACTIVE, trong moi test (ke ca test generic)
  virtual function void setup_interfaces();
    virtual apb_if v;
    foreach (env_cfg.master_cfg[i]) env_cfg.master_cfg[i].vif = find_vif(i);
    foreach (env_cfg.slave_cfg[i])
      if (uvm_config_db#(virtual apb_if)::get(this, "", $sformatf("apb_slave_if_%0d", i), v)) begin
        env_cfg.slave_cfg[i].vif       = v;
        env_cfg.slave_cfg[i].is_active = UVM_ACTIVE;
      end else
        env_cfg.slave_cfg[i].vif = find_vif(i);
    vif = env_cfg.master_cfg[0].vif;
  endfunction

  // Thiet lap address map (test con override)
  virtual function void setup_address_map();
    // Mac dinh: mot slave chiem toan bo vung dia chi
    if (env_cfg.num_slaves == 1) begin
      env_cfg.set_slave_addr_map(0, 32'h0000_0000, 32'hFFFF_FFFF);
    end else begin
      // Chia moi slave 4KB
      for (int i = 0; i < env_cfg.num_slaves; i++) begin
        env_cfg.set_slave_addr_map(i,
          i * 32'h0000_1000,
          (i + 1) * 32'h0000_1000 - 1);
      end
    end
  endfunction

  // Register model cua thiet ke (override; null: khong dung register layer)
  virtual function uvm_reg_block create_regmodel();
    return null;
  endfunction

  // Ham truy cap thanh ghi (master 0, khong chu ky idle, PPROT = 0)
  function apb_master_sequencer master_sqr(int unsigned i = 0);
    return env.master_agt[i].sequencer;
  endfunction

  // Mot lenh ghi; chk_resp = 1 thi bao loi neu response khac exp_resp
  task write_reg(bit [APB_MAX_ADDR_WIDTH-1:0] addr, bit [APB_MAX_DATA_WIDTH-1:0] data,
                 bit [APB_MAX_STRB_WIDTH-1:0] strb = '1,
                 bit chk_resp = 0, apb_resp_e exp_resp = APB_OKAY);
    apb_master_single_write_seq wr = apb_master_single_write_seq::type_id::create("write_reg");
    if (!wr.randomize() with { addr == local::addr; data == local::data; strb == local::strb;
                               prot == 0; delay == 0;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "write_reg: randomization failed")
    wr.start(master_sqr());
  endtask

  // Mot lenh doc; tra ve du lieu doc (4 trang thai) va response
  task read_reg(bit [APB_MAX_ADDR_WIDTH-1:0] addr, output logic [APB_MAX_DATA_WIDTH-1:0] data);
    apb_resp_e resp;
    read_reg_resp(addr, data, resp);
  endtask

  task read_reg_resp(bit [APB_MAX_ADDR_WIDTH-1:0] addr, output logic [APB_MAX_DATA_WIDTH-1:0] data,
                     output apb_resp_e resp, input bit chk_resp = 0, input apb_resp_e exp_resp = APB_OKAY);
    apb_master_single_read_seq rd = apb_master_single_read_seq::type_id::create("read_reg");
    if (!rd.randomize() with { addr == local::addr; prot == 0; delay == 0; exp_mask == 0;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "read_reg: randomization failed")
    rd.start(master_sqr());
    data = rd.rdata;
    resp = rd.resp;
  endtask

  // Mot lenh doc; bao loi neu (data & mask) khac (exp & mask)
  task check_reg(bit [APB_MAX_ADDR_WIDTH-1:0] addr, bit [APB_MAX_DATA_WIDTH-1:0] exp,
                 bit [APB_MAX_DATA_WIDTH-1:0] mask = '1);
    apb_master_single_read_seq rd = apb_master_single_read_seq::type_id::create("check_reg");
    if (!rd.randomize() with { addr == local::addr; prot == 0; delay == 0;
                               exp_data == local::exp; exp_mask == local::mask; chk_resp == 0; })
      `uvm_fatal(get_type_name(), "check_reg: randomization failed")
    rd.start(master_sqr());
  endtask

  // Cuoi elaboration: in topology
  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    `uvm_info(get_type_name(), "=== APB VIP Topology ===", UVM_LOW)
    uvm_top.print_topology();
  endfunction

  // Report phase
  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr;
    super.report_phase(phase);
    svr = uvm_report_server::get_server();
    if (svr.get_severity_count(UVM_ERROR) == 0 &&
        svr.get_severity_count(UVM_FATAL) == 0)
      `uvm_info(get_type_name(), "*** TEST PASSED ***", UVM_NONE)
    else
      `uvm_info(get_type_name(), "*** TEST FAILED ***", UVM_NONE)
  endfunction

endclass : apb_base_test

`endif // APB_BASE_TEST_SV
