// Test co so cua cac test AXI.

`ifndef AXI_BASE_TEST_SV
`define AXI_BASE_TEST_SV

class axi_base_test extends uvm_test;

  axi_env     env;
  axi_env_cfg env_cfg;

  // Khi testbench co slave RTL tren bus, agent slave 0 phai
  // PASSIVE (VIP va RTL khong duoc cung lai tin hieu phia slave).
  bit use_rtl_dut = 1;

  // Cac knob cua test generic
  bit [31:0]   addr_lo   = 32'h0000_0000;
  bit [31:0]   addr_hi   = 32'h0000_0FFF;
  int unsigned num_trans = 100;
  bit [31:0]   mem_windows[$];   // cac cua so bo nho can 4KB cho test random
                                 // (nhieu slave); rong = block 4KB chua addr_lo
  // cac transfer ma thiet ke nhan (test random): transfer narrow, ghi mot
  // phan (rand_partial_strb = 0: moi beat ghi ca word cua bus, dung cho
  // duong khong co byte strobe), burst WRAP va FIXED
  bit          rand_narrow = 1, rand_partial_strb = 1, rand_wrap = 1, rand_fixed = 1;
  bit          rand_interleave = 1;   // thiet ke chap nhan du lieu doc xen ke (test stress cho slave)

  // Register layer (chi tao khi create_regmodel() tra ve mot model)
  uvm_reg_block                     regmodel;
  axi_reg_adapter                   reg_adapter;
  uvm_reg_predictor #(axi_seq_item) reg_predictor;

  `uvm_component_utils(axi_base_test)

  function new(string name = "axi_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    virtual axi_if v;
    super.build_phase(phase);
    void'($value$plusargs("AXI_ADDR_LO=%h", addr_lo));
    void'($value$plusargs("AXI_ADDR_HI=%h", addr_hi));
    void'($value$plusargs("AXI_NUM_TRANS=%d", num_trans));

    env_cfg = axi_env_cfg::type_id::create("env_cfg");
    configure_topology();
    env_cfg.configure(env_cfg.num_masters, env_cfg.num_slaves);

    if (!uvm_config_db#(virtual axi_if)::get(this, "", "vif", env_cfg.master_cfg[0].vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found in test")
    env_cfg.slave_cfg[0].vif = env_cfg.master_cfg[0].vif;

    // +VIP_SLAVE_ACTIVE: chay test bat ky o che do VIP-VIP (dung voi top tb_vip)
    if ($test$plusargs("VIP_SLAVE_ACTIVE")) use_rtl_dut = 0;
    env_cfg.slave_cfg[0].is_active = use_rtl_dut ? UVM_PASSIVE : UVM_ACTIVE;
    `uvm_info("BASE_TEST", use_rtl_dut ? "RTL DUT mode: slave agent PASSIVE (RTL drives slave signals)"
                                       : "VIP-only mode: slave agent ACTIVE (VIP drives slave signals)", UVM_LOW)

    // VIP slave dat phia sau thiet ke
    foreach (env_cfg.slave_cfg[i])
      if (uvm_config_db#(virtual axi_if)::get(this, "", $sformatf("axi_slave_if_%0d", i), v)) begin
        env_cfg.slave_cfg[i].vif       = v;
        env_cfg.slave_cfg[i].is_active = UVM_ACTIVE;
      end

    configure_env();
    // Do chi phi mo phong: co the bo bot mot so phan cua environment
    if ($test$plusargs("VIP_NO_CHECKER"))    env_cfg.has_checker      = 0;
    if ($test$plusargs("VIP_NO_SCOREBOARD")) env_cfg.has_scoreboard   = 0;
    if ($test$plusargs("VIP_NO_COVERAGE"))   env_cfg.has_coverage     = 0;
    if ($test$plusargs("VIP_NO_PERF"))       env_cfg.has_perf_monitor = 0;
    uvm_config_db#(axi_env_cfg)::set(this, "env", "cfg", env_cfg);
    env = axi_env::type_id::create("env", this);

    regmodel = create_regmodel();
    if (regmodel != null) begin
      reg_adapter   = axi_reg_adapter::type_id::create("reg_adapter");
      reg_predictor = uvm_reg_predictor#(axi_seq_item)::type_id::create("reg_predictor", this);
    end
  endfunction

  // Register model tren master 0, predict tuong minh tu monitor master
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (regmodel != null) begin
      reg_adapter.data_bytes = env_cfg.data_width / 8;
      reg_adapter.protocol   = env_cfg.master_cfg[0].protocol;
      regmodel.default_map.set_sequencer(env.master_agt[0].sequencer, reg_adapter);
      regmodel.default_map.set_auto_predict(0);
      reg_predictor.map     = regmodel.default_map;
      reg_predictor.adapter = reg_adapter;
      env.master_agt[0].ap.connect(reg_predictor.bus_in);
    end
  endfunction

  virtual function void configure_topology();
  endfunction

  virtual function void configure_env();
  endfunction

  virtual function uvm_reg_block create_regmodel();
    return null;
  endfunction

  // Ham tien ich (master 0): truy cap word mot beat, ID 0, khong delay
  function axi_master_sequencer master_sqr(int unsigned i = 0);
    return env.master_agt[i].sequencer;
  endfunction

  // strb = 0: moi lane cua word; chk_resp = 1 thi kiem tra BRESP
  task write_reg(bit [31:0] addr, bit [31:0] data, bit [AXI_MAX_STRB_WIDTH-1:0] strb = 0,
                 bit chk_resp = 0, axi_resp_e exp_resp = AXI_RESP_OKAY);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("write_reg");
    int unsigned off = (addr % (env_cfg.data_width / 8)) & ~3;   // byte lane cua word
    bit [AXI_MAX_DATA_WIDTH-1:0] dw = data;                      // word dat len cac lane cua no
    bit [AXI_MAX_STRB_WIDTH-1:0] sw = strb;
    dw = dw << (8 * off);
    sw = sw << off;
    wr.data_bytes = env_cfg.data_width / 8;
    if (!wr.randomize() with { addr == local::addr; len == 0; size == 2; id == 0; delay == 0;
                               data[0] == dw;  strb[0] == sw;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "write_reg: randomization failed")
    wr.start(master_sqr());
  endtask

  task read_reg(bit [31:0] addr, output logic [31:0] data);
    axi_resp_e resp;
    read_reg_resp(addr, data, resp);
  endtask

  task read_reg_resp(bit [31:0] addr, output logic [31:0] data, output axi_resp_e resp,
                     input bit chk_resp = 0, input axi_resp_e exp_resp = AXI_RESP_OKAY);
    axi_master_read_seq rd = axi_master_read_seq::type_id::create("read_reg");
    rd.data_bytes = env_cfg.data_width / 8;
    if (!rd.randomize() with { addr == local::addr; len == 0; size == 2; id == 0; delay == 0; chk_data == 0;
                               chk_resp == local::chk_resp; exp_resp == local::exp_resp; })
      `uvm_fatal(get_type_name(), "read_reg: randomization failed")
    rd.start(master_sqr());
    data = rd.data[0] >> (8 * (addr % (env_cfg.data_width / 8) & ~3));   // word duoc tro toi trong beat
    resp = rd.resp.size() ? rd.resp[0] : AXI_RESP_OKAY;
  endtask

  // Bao loi neu (word & mask) khac (exp & mask)
  task check_reg(bit [31:0] addr, bit [31:0] exp, bit [31:0] mask = 32'hFFFF_FFFF);
    logic [31:0] d;
    read_reg(addr, d);
    if ((d & mask) !== (exp & mask))
      `uvm_error(get_type_name(), $sformatf("Read 0x%08h: 0x%08h, expected 0x%08h (mask 0x%08h)", addr, d, exp, mask))
  endtask

  function void end_of_elaboration_phase(uvm_phase phase);
    uvm_top.print_topology();
  endfunction

endclass : axi_base_test

`endif
