// Cac test dung VIP master va VIP slave active.

`ifndef APB_VIP_TEST_SV
`define APB_VIP_TEST_SV

// Test co so cho che do chi co VIP (VIP slave o che do ACTIVE)
class apb_vip_base_test extends apb_base_test;

  `uvm_component_utils(apb_vip_base_test)

  function new(string name = "apb_vip_base_test", uvm_component parent);
    super.new(name, parent);
    // Agent slave ACTIVE de no lai response tren bus (agent dung apb_agent_cfg.is_active;
    // tb_top ngat DUT RTL ra voi cac test apb_vip_*)
    vip_slave_active = 1;
  endfunction

endclass : apb_vip_base_test

// Test sanity cho VIP
class apb_vip_sanity_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_sanity_test)

  function new(string name = "apb_vip_sanity_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_random_seq m_seq;
    apb_slave_response_seq s_seq;

    phase.raise_objection(this);

    m_seq = apb_master_random_seq::type_id::create("m_seq");
    if (!m_seq.randomize() with { num_trans == 50; }) `uvm_fatal(get_type_name(), "randomization failed")

    s_seq = apb_slave_response_seq::type_id::create("s_seq");
    s_seq.num_resp = 60; // Them mot chut de chac chan bat het cac request
    s_seq.max_delay = 6;  // 0-6 wait state PREADY

    fork
      m_seq.start(env.vsqr.master_sqr[0]);
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_any

    #100;
    phase.drop_objection(this);
  endtask
endclass : apb_vip_sanity_test

// Test tiem loi tu VIP master (dia chi khong can)
class apb_vip_master_error_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_master_error_test)

  function new(string name = "apb_vip_master_error_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Protocol checker phai bat duoc cac dia chi khong can
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PADDR_ALIGNMENT");
    // Can PADDR chi la khuyen nghi trong IHI 0024: strict mode bien no thanh loi
    uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_error_seq m_seq;
    apb_slave_response_seq s_seq;

    phase.raise_objection(this);
    
    `uvm_info(get_type_name(), "EXPECT PROTOCOL CHECKER ERROR: [PADDR_ALIGNMENT]", UVM_LOW)

    m_seq = apb_master_error_seq::type_id::create("m_seq");
    if (!m_seq.randomize() with { num_errors == 3; }) `uvm_fatal(get_type_name(), "randomization failed")

    s_seq = apb_slave_response_seq::type_id::create("s_seq");
    s_seq.num_resp = 5;

    fork
      m_seq.start(env.vsqr.master_sqr[0]);
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_any

    #100;
    phase.drop_objection(this);
  endtask
endclass : apb_vip_master_error_test

// Test tiem SLVERR/wait state tu VIP slave
class apb_vip_slave_error_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_slave_error_test)

  function new(string name = "apb_vip_slave_error_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Scoreboard phai bat duoc cac response PSLVERR tiem vao
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "APB_SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_master_random_seq m_seq;
    apb_slave_error_seq s_seq;

    phase.raise_objection(this);

    `uvm_info(get_type_name(), "EXPECT SLVERR AND DELAYS FROM SLAVE VIP", UVM_LOW)

    m_seq = apb_master_random_seq::type_id::create("m_seq");
    if (!m_seq.randomize() with { num_trans == 20; }) `uvm_fatal(get_type_name(), "randomization failed")

    s_seq = apb_slave_error_seq::type_id::create("s_seq");
    // ti le loi 30%, toi da 5 wait state
    s_seq.error_rate = 30;
    s_seq.max_delay = 5;
    s_seq.num_resp = 25;

    fork
      m_seq.start(env.vsqr.master_sqr[0]);
      s_seq.start(env.vsqr.slave_sqr[0]);
    join_any

    #100;
    phase.drop_objection(this);
  endtask
endclass : apb_vip_slave_error_test

// Do chinh xac cua performance monitor: so lieu tinh truoc duoc bang cong thuc
//   Slave tra loi voi so wait state co dinh w (0, 1, 3).
//   Voi N lenh ghi va N lenh doc co strobe biet truoc, moi transfer ton
//   SETUP + ACCESS + w chu ky, nen trong moi pha monitor phai dem duoc
//     latency  = 1 + w moi transfer (SETUP -> het ACCESS)
//     stall    = w moi transfer (ACCESS voi PREADY thap)
//     busy     = 2 + w moi transfer (so chu ky co PSEL)
//     bytes    = tong so lane PSTRB (ghi), do rong bus (doc)
//   Chu ky idle giua cac transfer khong tinh vao bo dem nao o tren.
class apb_vip_perf_check_test extends apb_vip_base_test;
  `uvm_component_utils(apb_vip_perf_check_test)

  function new(string name = "apb_vip_perf_check_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  function void check_fig(string what, int unsigned w, longint unsigned exp, longint unsigned got);
    if (exp != got)
      `uvm_error("PERF_CHECK", $sformatf("w=%0d %s: expected %0d, measured %0d", w, what, exp, got))
    else
      `uvm_info("PERF_CHECK", $sformatf("w=%0d %-10s expected %0d, measured %0d", w, what, exp, got), UVM_LOW)
  endfunction

  virtual task run_phase(uvm_phase phase);
    localparam int N = 8;
    bit [APB_MAX_STRB_WIDTH-1:0] strb[N] = '{4'hF, 4'h1, 4'h3, 4'h8, 4'hC, 4'hF, 4'h6, 4'h2};
    int unsigned waits[3] = '{0, 1, 3};
    int unsigned bus_bytes = env_cfg.data_width / 8;
    vip_perf_stats st = env.perf_mon.stats;
    phase.raise_objection(this);
    foreach (waits[k]) begin
      int unsigned w = waits[k];
      longint unsigned c0, b0, s0, wb0, rb0, wn0, rn0, wl0, rl0, wb_exp = 0;
      logic [APB_MAX_DATA_WIDTH-1:0] d;
      env_cfg.slave_cfg[0].min_resp_delay = w;
      env_cfg.slave_cfg[0].max_resp_delay = w;
      repeat (3) @(posedge vif.PCLK);
      b0 = st.busy; s0 = st.stall; wb0 = st.wr_bytes; rb0 = st.rd_bytes;
      wn0 = st.wr_count; rn0 = st.rd_count; wl0 = st.wr_lat_sum; rl0 = st.rd_lat_sum;
      for (int i = 0; i < N; i++) begin
        write_reg(32'h100 + 4 * i, 32'hA5A5_0000 + i, strb[i]);
        wb_exp += $countones(strb[i] & ((1 << bus_bytes) - 1));
      end
      for (int i = 0; i < N; i++) read_reg(32'h100 + 4 * i, d);
      repeat (3) @(posedge vif.PCLK);
      check_fig("wr_count", w, N, st.wr_count - wn0);
      check_fig("rd_count", w, N, st.rd_count - rn0);
      check_fig("wr_bytes", w, wb_exp, st.wr_bytes - wb0);
      check_fig("rd_bytes", w, N * bus_bytes, st.rd_bytes - rb0);
      check_fig("wr_lat_sum", w, N * (1 + w), st.wr_lat_sum - wl0);
      check_fig("rd_lat_sum", w, N * (1 + w), st.rd_lat_sum - rl0);
      check_fig("stall", w, 2 * N * w, st.stall - s0);
      check_fig("busy", w, 2 * N * (2 + w), st.busy - b0);
    end
    phase.drop_objection(this);
  endtask
endclass : apb_vip_perf_check_test

`endif // APB_VIP_TEST_SV
