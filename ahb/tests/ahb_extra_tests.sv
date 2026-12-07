`ifndef AHB_EXTRA_TESTS_SV
`define AHB_EXTRA_TESTS_SV

// Slave AHB active voi wait state ngau nhien (VIP-VIP)
// Thu pipeline bi dung: master phai giu address phase cua transfer N+1
// trong luc data phase cua transfer N bi keo dai.
class ahb_active_slave_wait_test extends ahb_base_test;
  `uvm_component_utils(ahb_active_slave_wait_test)

  function new(string name = "ahb_active_slave_wait_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].max_resp_delay = 3;
  endfunction

  task incr8(bit [31:0] a, ahb_direction_e d);
    ahb_master_incr_burst_seq b = ahb_master_incr_burst_seq::type_id::create("burst");
    if (!b.randomize() with { length == 8; start_addr == a; write_type == d; })
      `uvm_error("TEST", "Randomization failed")
    b.start(master_sqr());
  endtask

  virtual task run_phase(uvm_phase phase);
    ahb_multi_size_seq multi_seq = ahb_multi_size_seq::type_id::create("multi_seq");
    phase.raise_objection(this);
    #50ns;
    multi_seq.start(master_sqr());
    for (int i = 0; i < 4; i++) begin
      incr8(32'h0000_2000 + i*32'h40, AHB_WRITE);
      incr8(32'h0000_2000 + i*32'h40, AHB_READ);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// ERROR hai chu ky tu RTL (vung loi 0xF080-0xF0FF cua ahb_slave_mem).
// Kiem tra master huy address phase dang cho (IDLE o chu ky ERROR thu 2),
// phat lai transfer doc lap, bo phan con lai cua burst bi loi, va
// scoreboard bao cac response ERROR. Protocol checker phai sach loi.
class ahb_rtl_error_test extends ahb_base_test;
  `uvm_component_utils(ahb_rtl_error_test)

  function new(string name = "ahb_rtl_error_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "AHB_SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_master_incr_burst_seq burst_seq = ahb_master_incr_burst_seq::type_id::create("err_burst");
    phase.raise_objection(this);
    #50ns;
    // ghi tot, ghi bi loi, roi mot transfer tot pipeline ngay sau
    for (int i = 0; i < 3; i++)
      write_reg((i == 1) ? 32'h0000_F090 : 32'h0000_0100 + 4*i, 32'hC0DE_0000 + i);
    // doc lai cac o nho tot (van phai khop)
    for (int i = 0; i < 3; i += 2) send_read(32'h0000_0100 + 4*i);
    // burst chay vao vung loi: cac beat con lai bi bo
    if (!burst_seq.randomize() with { length == 8; start_addr == 32'h0000_F070; write_type == AHB_WRITE; })
      `uvm_error("TEST", "Randomization failed")
    burst_seq.start(master_sqr());
    // traffic sau loi phai chay binh thuong
    write_reg(32'h0000_0200, 32'h600D_600D);
    send_read(32'h0000_0200);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass

// Do chinh xac cua performance monitor: so lieu tinh truoc duoc bang cong thuc
//   Slave tra loi voi so wait state co dinh w (0, 1, 3);
//   transfer don va burst INCR8 (beat pipeline), size word.
//   Trong moi pha monitor phai dem, cho moi transfer:
//     latency = 1 + w (address duoc nhan -> data phase xong)
//     stall   = w     (data phase bi HREADY thap keo dai)
//     busy    = 1     (chu ky data phase ket thuc)
//     bytes   = 4     (2^HSIZE)
class ahb_perf_check_test extends ahb_base_test;
  `uvm_component_utils(ahb_perf_check_test)

  function new(string name = "ahb_perf_check_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
  endfunction

  function void check_fig(string what, int unsigned w, longint unsigned exp, longint unsigned got);
    if (exp != got)
      `uvm_error("PERF_CHECK", $sformatf("w=%0d %s: expected %0d, measured %0d", w, what, exp, got))
    else
      `uvm_info("PERF_CHECK", $sformatf("w=%0d %-10s expected %0d, measured %0d", w, what, exp, got), UVM_LOW)
  endfunction

  task incr8(bit [31:0] a, ahb_direction_e d);
    ahb_master_incr_burst_seq b = ahb_master_incr_burst_seq::type_id::create("burst");
    if (!b.randomize() with { length == 8; start_addr == a; write_type == d; })
      `uvm_error("TEST", "Randomization failed")
    b.start(master_sqr());
  endtask

  virtual task run_phase(uvm_phase phase);
    localparam int N = 8, NB = 2;          // N transfer don, NB burst INCR8 moi chieu
    int unsigned waits[3] = '{0, 1, 3};
    vip_perf_stats st = env.perf_mon.stats;
    phase.raise_objection(this);
    #50ns;
    foreach (waits[k]) begin
      int unsigned w = waits[k];
      longint unsigned n = N + 8 * NB;     // so transfer moi chieu
      longint unsigned b0, s0, wb0, rb0, wn0, rn0, wl0, rl0;
      logic [AHB_MAX_DATA_WIDTH-1:0] d;
      env_cfg.slave_cfg[0].min_resp_delay = w;
      env_cfg.slave_cfg[0].max_resp_delay = w;
      #30ns;
      b0 = st.busy; s0 = st.stall; wb0 = st.wr_bytes; rb0 = st.rd_bytes;
      wn0 = st.wr_count; rn0 = st.rd_count; wl0 = st.wr_lat_sum; rl0 = st.rd_lat_sum;
      for (int i = 0; i < N; i++) write_reg(32'h100 + 4 * i, 32'h5A5A_0000 + i);
      for (int i = 0; i < NB; i++) incr8(32'h200 + 32 * i, AHB_WRITE);
      for (int i = 0; i < N; i++) read_reg(32'h100 + 4 * i, d);
      for (int i = 0; i < NB; i++) incr8(32'h200 + 32 * i, AHB_READ);
      #100ns;
      check_fig("wr_count", w, n, st.wr_count - wn0);
      check_fig("rd_count", w, n, st.rd_count - rn0);
      check_fig("wr_bytes", w, 4 * n, st.wr_bytes - wb0);
      check_fig("rd_bytes", w, 4 * n, st.rd_bytes - rb0);
      check_fig("wr_lat_sum", w, n * (1 + w), st.wr_lat_sum - wl0);
      check_fig("rd_lat_sum", w, n * (1 + w), st.rd_lat_sum - rl0);
      check_fig("stall", w, 2 * n * w, st.stall - s0);
      check_fig("busy", w, 2 * n, st.busy - b0);
    end
    phase.drop_objection(this);
  endtask
endclass : ahb_perf_check_test

`endif
