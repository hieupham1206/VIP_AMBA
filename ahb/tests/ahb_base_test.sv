// Test co so cua cac test AHB.

`ifndef AHB_BASE_TEST_SV
`define AHB_BASE_TEST_SV

class ahb_base_test extends uvm_test;
  `uvm_component_utils(ahb_base_test)

  ahb_env_cfg env_cfg;
  ahb_env     env;

  // Cac knob cua test generic
  bit [31:0]   addr_lo   = 32'h0000_0000;
  bit [31:0]   addr_hi   = 32'h0000_0FFF;
  int unsigned num_trans = 100;
  // Mo ta testbench dung cho cac test random generic: cac cua so bo nho
  // (can 1KB; mac dinh la block chua addr_lo), transfer nho nhat va lon nhat
  // tinh bang byte ma thiet ke nhan (0 = bang do rong bus)
  bit [31:0]   mem_windows[$];
  int unsigned min_xfer_bytes = 1;
  int unsigned max_xfer_bytes = 0;

  // Register layer (chi tao khi create_regmodel() tra ve mot model)
  uvm_reg_block                     regmodel;
  ahb_reg_adapter                   reg_adapter;
  uvm_reg_predictor #(ahb_seq_item) reg_predictor;

  function new(string name = "ahb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'($value$plusargs("AHB_ADDR_LO=%h", addr_lo));
    void'($value$plusargs("AHB_ADDR_HI=%h", addr_hi));
    void'($value$plusargs("AHB_NUM_TRANS=%d", num_trans));

    env_cfg = ahb_env_cfg::type_id::create("env_cfg");
    configure_topology();
    env_cfg.configure();
    setup_interfaces();
    // +VIP_SLAVE_ACTIVE: agent slave 0 tra loi tren bus master (VIP-VIP,
    // testbench ngat DUT ra), giong base test cua APB va AXI
    if ($test$plusargs("VIP_SLAVE_ACTIVE")) env_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
    configure_env();
    // Do chi phi mo phong: co the bo bot mot so phan cua environment
    if ($test$plusargs("VIP_NO_CHECKER"))    env_cfg.has_checker      = 0;
    if ($test$plusargs("VIP_NO_SCOREBOARD")) env_cfg.has_scoreboard   = 0;
    if ($test$plusargs("VIP_NO_COVERAGE"))   env_cfg.has_coverage     = 0;
    if ($test$plusargs("VIP_NO_PERF"))       env_cfg.has_perf_monitor = 0;

    // Watchdog (env_cfg.watchdog_timeout) duoc bat trong run_phase cua env
    uvm_config_db#(ahb_env_cfg)::set(this, "*", "cfg", env_cfg);
    env = ahb_env::type_id::create("env", this);

    regmodel = create_regmodel();
    if (regmodel != null) begin
      reg_adapter   = ahb_reg_adapter::type_id::create("reg_adapter");
      reg_predictor = uvm_reg_predictor#(ahb_seq_item)::type_id::create("reg_predictor", this);
    end
  endfunction

  // Register model tren master 0, predict tuong minh tu monitor master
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

  // So agent (truoc khi tao cau hinh cho agent)
  virtual function void configure_topology();
  endfunction

  // Cau hinh agent (sau khi tao): che do slave, wait state, ...
  virtual function void configure_env();
  endfunction

  // Bus cua tung agent: agent tim vif_name cua no, roi den "vif". Testbench
  // nao dat VIP slave phia sau thiet ke thi dang ky bus do voi ten
  // "ahb_slave_if_<i>": agent slave i se chay tren bus do, o che do ACTIVE, trong moi test.
  virtual function void setup_interfaces();
    virtual ahb_if v;
    foreach (env_cfg.slave_cfg[i])
      if (uvm_config_db#(virtual ahb_if)::get(this, "", $sformatf("ahb_slave_if_%0d", i), v)) begin
        env_cfg.slave_cfg[i].vif       = v;
        env_cfg.slave_cfg[i].is_active = UVM_ACTIVE;
      end
  endfunction

  virtual function uvm_reg_block create_regmodel();
    return null;
  endfunction

  // Ham tien ich (master 0)
  function ahb_master_sequencer master_sqr(int unsigned i = 0);
    return env.master_agt[i].sequencer;
  endfunction

  // Mot lenh ghi don; chk_resp = 1 thi doi response va kiem tra
  task write_reg(bit [31:0] addr, bit [AHB_MAX_DATA_WIDTH-1:0] data, ahb_size_e size = AHB_SIZE_32,
                 bit chk_resp = 0, ahb_resp_e exp_resp = AHB_OKAY);
    ahb_master_single_write_seq wr = ahb_master_single_write_seq::type_id::create("write_reg");
    wr.data_bytes = env_cfg.data_width / 8;
    if (!wr.randomize() with { addr == local::addr; data == local::data; size == local::size;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "write_reg: randomization failed")
    wr.start(master_sqr());
  endtask

  // Mot lenh doc don, khong doi (scoreboard kiem tra du lieu)
  task send_read(bit [31:0] addr, ahb_size_e size = AHB_SIZE_32);
    ahb_master_single_read_seq rd = ahb_master_single_read_seq::type_id::create("send_read");
    rd.data_bytes = env_cfg.data_width / 8;
    if (!rd.randomize() with { addr == local::addr; size == local::size; wait_resp == 0; exp_mask == 0; chk_resp == 0; })
      `uvm_fatal(get_type_name(), "send_read: randomization failed")
    rd.start(master_sqr());
  endtask

  // Mot lenh doc don; tra ve du lieu doc (2^size byte thap) va response
  task read_reg(bit [31:0] addr, output logic [AHB_MAX_DATA_WIDTH-1:0] data,
                input ahb_size_e size = AHB_SIZE_32);
    ahb_resp_e resp;
    read_reg_resp(addr, data, resp, size);
  endtask

  task read_reg_resp(bit [31:0] addr, output logic [AHB_MAX_DATA_WIDTH-1:0] data, output ahb_resp_e resp,
                     input ahb_size_e size = AHB_SIZE_32, input bit chk_resp = 0, input ahb_resp_e exp_resp = AHB_OKAY);
    ahb_master_single_read_seq rd = ahb_master_single_read_seq::type_id::create("read_reg");
    rd.data_bytes = env_cfg.data_width / 8;
    if (!rd.randomize() with { addr == local::addr; size == local::size; wait_resp == 1; exp_mask == 0;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "read_reg: randomization failed")
    rd.start(master_sqr());
    data = rd.rdata;
    resp = rd.resp;
  endtask

  // Mot lenh doc don; bao loi neu (data & mask) khac (exp & mask)
  task check_reg(bit [31:0] addr, bit [AHB_MAX_DATA_WIDTH-1:0] exp,
                 bit [AHB_MAX_DATA_WIDTH-1:0] mask = 32'hFFFF_FFFF, ahb_size_e size = AHB_SIZE_32);
    ahb_master_single_read_seq rd = ahb_master_single_read_seq::type_id::create("check_reg");
    rd.data_bytes = env_cfg.data_width / 8;
    if (!rd.randomize() with { addr == local::addr; size == local::size; wait_resp == 1;
                               exp_data == local::exp; exp_mask == local::mask; chk_resp == 0; })
      `uvm_fatal(get_type_name(), "check_reg: randomization failed")
    rd.start(master_sqr());
  endtask

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    uvm_top.print_topology();
  endfunction

  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr;
    super.report_phase(phase);
    svr = uvm_report_server::get_server();
    if (svr.get_severity_count(UVM_ERROR) == 0 && svr.get_severity_count(UVM_FATAL) == 0)
      `uvm_info(get_type_name(), "*** TEST PASSED ***", UVM_NONE)
    else
      `uvm_info(get_type_name(), "*** TEST FAILED ***", UVM_NONE)
  endfunction

endclass

// Chay tren ahb_slave_buggy (tb_top chon): du lieu doc bi sai o 0x10
class ahb_single_rw_test extends ahb_base_test;
  `uvm_component_utils(ahb_single_rw_test)

  function new(string name = "ahb_single_rw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0, 32'hCAFEBA11);
    send_read(32'h0);
    write_reg(32'h10, 32'h11223344);   // dia chi co loi
    send_read(32'h10);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif // AHB_BASE_TEST_SV
