`ifndef AXI_VIP_TESTS_SV
`define AXI_VIP_TESTS_SV

// Cac test VIP-VIP (chay tren tb_vip: khong co RTL, agent slave ACTIVE)
// Thu cac tinh nang cua slave active: bo doc khong theo thu tu,
// xen ke du lieu doc, exclusive monitor va tiem loi.
class axi_vip_base_test extends axi_base_test;
  `uvm_component_utils(axi_vip_base_test)

  function new(string name = "axi_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    use_rtl_dut = 0; // agent slave ACTIVE
  endfunction

  // Burst INCR gom blen+1 word voi du lieu seed, seed+1, ... (axi_master_write_seq)
  task wr_burst(bit [31:0] a, bit [3:0] tid, bit [31:0] seed, output axi_resp_e r,
                input int blen = 3, input axi_lock_e lk = AXI_LOCK_NORMAL);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    if (!wr.randomize() with { addr == a; id == tid; len == blen; size == 2; lock == lk; delay == 0;
                               foreach (data[k]) data[k] == seed + k; })
      `uvm_fatal("SEQ", "Randomization failed")
    wr.start(master_sqr());
    r = wr.resp;
  endtask

  // Doc burst INCR gom blen+1 word (axi_master_read_seq)
  task rd_burst(bit [31:0] a, bit [3:0] tid, output axi_resp_e r, output logic [AXI_MAX_DATA_WIDTH-1:0] d[$],
                input int blen = 3, input axi_lock_e lk = AXI_LOCK_NORMAL);
    axi_master_read_seq rd = axi_master_read_seq::type_id::create("rd");
    if (!rd.randomize() with { addr == a; id == tid; len == blen; size == 2; lock == lk; delay == 0; })
      `uvm_fatal("SEQ", "Randomization failed")
    rd.start(master_sqr());
    r = rd.resp.size() ? rd.resp[0] : AXI_RESP_OKAY;
    d = rd.data;
  endtask
endclass

// Response doc khong theo thu tu + xen ke
class axi_vip_ooo_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_ooo_test)

  function new(string name = "axi_vip_ooo_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void configure_env();
    env_cfg.slave_cfg[0].enable_ooo_response    = 1;
    env_cfg.slave_cfg[0].enable_read_interleave = 1;
    env_cfg.slave_cfg[0].max_resp_delay         = 3;
    env_cfg.master_cfg[0].rready_backpressure_pct = 20;
  endfunction

  task run_phase(uvm_phase phase);
    axi_resp_e r;
    phase.raise_objection(this);
    // Nap truoc 8 vung, moi ID mot vung
    for (int i = 0; i < 8; i++) wr_burst(32'h4000 + 32'h40*i, i, 32'hA000_0000 + (i << 8), r);
    // 8 lenh doc dong thoi voi ID khac nhau (+ 2 lenh nua tren ID 0 de kiem tra thu tu cung ID)
    for (int i = 0; i < 10; i++) begin
      automatic int k = i;
      fork begin
        axi_resp_e rr;
        logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
        int region = (k < 8) ? k : k - 8;
        rd_burst(32'h4000 + 32'h40*region, (k < 8) ? k : 0, rr, d);
        if (d.size() != 4 || d[0] != (32'hA000_0000 + (region << 8)))
          `uvm_error("OOO_TEST", $sformatf("Read %0d returned wrong data/beat count (beats=%0d, data[0]=0x%0h)",
                     k, d.size(), d.size() ? d[0] : 'x))
      end join_none
    end
    wait fork;
    #500ns;
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.slave_agt[0].driver.n_ooo_completions == 0)
      `uvm_error("OOO_TEST", "Out-of-order completion was never exercised")
    if (env.slave_agt[0].driver.n_interleaved_beats == 0)
      `uvm_error("OOO_TEST", "Read-data interleaving was never exercised")
  endfunction
endclass

// Exclusive access: truong hop thanh cong va that bai
class axi_vip_exclusive_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_exclusive_test)

  function new(string name = "axi_vip_exclusive_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_resp_e r;
    logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
    phase.raise_objection(this);
    // 1) Doc exclusive + ghi exclusive, khong bi xen -> EXOKAY, EXOKAY
    rd_burst(32'h5000, 2, r, d, 0, AXI_LOCK_EXCLUSIVE);
    if (r != AXI_RESP_EXOKAY) `uvm_error("EXCL_TEST", $sformatf("Exclusive read: expected EXOKAY, got %s", r.name()))
    wr_burst(32'h5000, 2, 32'h1111_0001, r, 0, AXI_LOCK_EXCLUSIVE);
    if (r != AXI_RESP_EXOKAY) `uvm_error("EXCL_TEST", $sformatf("Exclusive write (no interference): expected EXOKAY, got %s", r.name()))
    // 2) Doc exclusive, co lenh ghi thuong xen vao, ghi exclusive -> OKAY va bo nho khong doi
    rd_burst(32'h5000, 2, r, d, 0, AXI_LOCK_EXCLUSIVE);
    wr_burst(32'h5000, 5, 32'h2222_0002, r, 0, AXI_LOCK_NORMAL);
    wr_burst(32'h5000, 2, 32'h3333_0003, r, 0, AXI_LOCK_EXCLUSIVE);
    if (r != AXI_RESP_OKAY) `uvm_error("EXCL_TEST", $sformatf("Exclusive write after interference: expected OKAY, got %s", r.name()))
    // Doc lai: scoreboard xac nhan bo nho van giu 0x2222_0002
    rd_burst(32'h5000, 1, r, d, 0);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Tiem loi tu slave: SLVERR khi ghi, du lieu doc bi sai.
// Scoreboard phai bat ca hai (loi mong doi).
class axi_vip_err_resp_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_err_resp_test)

  function new(string name = "axi_vip_err_resp_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_RESP,SCB_FAIL");
    super.build_phase(phase);
  endfunction

  function void configure_env();
    env_cfg.slave_cfg[0].set_error(axi_err_inject_e'(AXI_ERR_BRESP_SLVERR | AXI_ERR_RDATA_CORRUPT), 2);
  endfunction

  task run_phase(uvm_phase phase);
    axi_resp_e r;
    logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) wr_burst(32'h6000 + 32'h40*i, i, 32'hE000_0000 + i, r);
    for (int i = 0; i < 4; i++) rd_burst(32'h6000 + 32'h40*(i % 2), i, r, d);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Vi pham giao thuc phia slave, tiem qua axi_slave_driver_cb:
//   lenh ghi 2: EXOKAY cho lenh ghi thuong -> BRESP_EXOKAY_MATCH, scoreboard SCB_RESP
//   lenh doc 2 (doc burst da ghi): RDATA = X -> NO_X_RDATA, scoreboard SCB_FAIL
class axi_slave_inject_cb extends axi_slave_driver_cb;
  `uvm_object_utils(axi_slave_inject_cb)
  int unsigned n_wr, n_rd;

  function new(string name = "axi_slave_inject_cb");
    super.new(name);
  endfunction

  virtual task pre_respond(axi_slave_driver driver, axi_seq_item rsp);
    if (rsp.direction == AXI_WRITE && ++n_wr == 2) rsp.inject = AXI_INJ_SLV_EXOKAY_NORMAL;
    if (rsp.direction == AXI_READ  && ++n_rd == 2) rsp.inject = AXI_INJ_SLV_RDATA_X;
  endtask
endclass

class axi_vip_slave_cb_err_inj_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_slave_cb_err_inj_test)
  axi_slave_inject_cb cb;

  function new(string name = "axi_vip_slave_cb_err_inj_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "BRESP_EXOKAY_MATCH,SCB_RESP,NO_X_RDATA,SCB_FAIL");
    super.build_phase(phase);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    cb = axi_slave_inject_cb::type_id::create("cb");
    uvm_callbacks#(axi_slave_driver, axi_slave_driver_cb)::add(env.slave_agt[0].driver, cb);
  endfunction

  task run_phase(uvm_phase phase);
    axi_resp_e r;
    logic [AXI_MAX_DATA_WIDTH-1:0] d[$];
    phase.raise_objection(this);
    for (int i = 0; i < 3; i++) wr_burst(32'h7000 + 32'h40*i, i, 32'h7700_0000 + 32'h100*i, r);
    for (int i = 0; i < 3; i++) rd_burst(32'h7000 + 32'h40*i, i, r, d);
    #200ns;
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.slave_agt[0].driver.n_injected != 2)
      `uvm_error("SLV_INJ", $sformatf("%0d slave-side violations injected, 2 expected", env.slave_agt[0].driver.n_injected))
  endfunction
endclass

// Do chinh xac cua performance monitor: so lieu tinh truoc duoc bang cong thuc
//   Moi luc chi mot transaction (moi sequence doi response cua no), nen
//   beat W va R khong bao gio chung mot chu ky. Moi pha, voi N transaction
//   mot beat (WSTRB biet truoc) va NB burst INCR4 moi chieu:
//     wr_count = rd_count = N + NB
//     wr_bytes = tong so lane WSTRB,  rd_bytes = 4 moi beat doc
//     busy     = so beat W + so beat R
//   Slave tre response B va beat doc dau tien w chu ky
//   (w = 0, 1, 3) va bat WREADY hai chu ky sau WVALID, khi da
//   nhan dia chi (WVALID di cung AWVALID). Voi transaction
//   b beat:
//     latency doc  AR -> RLAST = b + 1 + w
//     latency ghi  AW -> B     = b + 3 + w
//     stall                    = 2 moi lenh ghi (W doi WREADY)
//   O pha cuoi (w = 0) slave giu WREADY thap them mot chu ky truoc
//   moi beat W: stall va latency ghi tang them mot cho moi beat W.
class axi_vip_perf_check_test extends axi_vip_base_test;
  `uvm_component_utils(axi_vip_perf_check_test)

  function new(string name = "axi_vip_perf_check_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void check_fig(string what, string ph, longint unsigned exp, longint unsigned got);
    if (exp != got)
      `uvm_error("PERF_CHECK", $sformatf("%s %s: expected %0d, measured %0d", ph, what, exp, got))
    else
      `uvm_info("PERF_CHECK", $sformatf("%-14s %-10s expected %0d, measured %0d", ph, what, exp, got), UVM_LOW)
  endfunction

  virtual task run_phase(uvm_phase phase);
    localparam int N = 8, NB = 2, BEATS = N + 4 * NB;
    bit [AXI_MAX_STRB_WIDTH-1:0] strb[N] = '{4'hF, 4'h1, 4'h3, 4'h8, 4'hC, 4'hF, 4'h6, 4'h2};
    int unsigned waits[4] = '{0, 1, 3, 0};
    vip_perf_stats st = env.perf_mon.stats;
    phase.raise_objection(this);
    #50ns;
    foreach (waits[k]) begin
      int unsigned w = waits[k];
      bit          bp = (k == 3);
      string       ph = bp ? "w=0 WREADY-bp" : $sformatf("w=%0d", w);
      longint unsigned b0, wb0, rb0, wn0, rn0, rl0, wl0, s0, wb_exp = 0;
      logic [31:0] d;
      logic [AXI_MAX_DATA_WIDTH-1:0] dq[$];
      axi_resp_e r;
      env_cfg.slave_cfg[0].min_resp_delay = w;
      env_cfg.slave_cfg[0].max_resp_delay = w;
      env_cfg.slave_cfg[0].wready_backpressure_pct = bp ? 100 : 0;
      #30ns;
      b0 = st.busy; wb0 = st.wr_bytes; rb0 = st.rd_bytes; s0 = st.stall;
      wn0 = st.wr_count; rn0 = st.rd_count; rl0 = st.rd_lat_sum; wl0 = st.wr_lat_sum;
      for (int i = 0; i < N; i++) begin
        write_reg(32'h100 + 4 * i, 32'h3C3C_0000 + i, strb[i]);
        wb_exp += $countones(strb[i]);
      end
      for (int i = 0; i < NB; i++) begin
        wr_burst(32'h200 + 16 * i, 0, 32'h1000 * i, r);
        wb_exp += 16;
      end
      for (int i = 0; i < N; i++) read_reg(32'h100 + 4 * i, d);
      for (int i = 0; i < NB; i++) rd_burst(32'h200 + 16 * i, 0, r, dq);
      #100ns;
      check_fig("wr_count", ph, N + NB, st.wr_count - wn0);
      check_fig("rd_count", ph, N + NB, st.rd_count - rn0);
      check_fig("wr_bytes", ph, wb_exp, st.wr_bytes - wb0);
      check_fig("rd_bytes", ph, 4 * BEATS, st.rd_bytes - rb0);
      check_fig("busy", ph, 2 * BEATS, st.busy - b0);
      check_fig("rd_lat_sum", ph, BEATS + (N + NB) * (1 + w), st.rd_lat_sum - rl0);
      check_fig("wr_lat_sum", ph, BEATS + (N + NB) * (3 + w) + (bp ? BEATS : 0), st.wr_lat_sum - wl0);
      check_fig("stall", ph, 2 * (N + NB) + (bp ? BEATS : 0), st.stall - s0);
    end
    phase.drop_objection(this);
  endtask
endclass : axi_vip_perf_check_test

`endif
