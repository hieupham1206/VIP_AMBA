// Cac test cho AXI crossbar 2x2 cua A. Forencich.

`ifndef AXI_CROSSBAR_TESTS_SV
`define AXI_CROSSBAR_TESTS_SV

`include "axi_base_test.sv"

class axi_crossbar_base_test extends axi_base_test;
  `uvm_component_utils(axi_crossbar_base_test)

  function new(string name = "axi_crossbar_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_topology();
    env_cfg.num_masters = 2;
    env_cfg.num_slaves  = 2;
  endfunction

  virtual function void configure_env();
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "m_vif1", env_cfg.master_cfg[1].vif))
      `uvm_fatal("NO_VIF1", "Virtual interface m_vif1 not found!")
    // Cong master cua crossbar mang {cong nguon, ID}: 1 + S_ID_WIDTH = 5 bit
    env_cfg.slave_cfg[0].id_width = 5;
    env_cfg.slave_cfg[1].id_width = 5;
    env_cfg.has_perf_monitor      = 0;
  endfunction

  // ghi mot word, roi doc lai va so voi data, tu master m
  task wr_rd(int unsigned m, bit [31:0] addr, bit [31:0] data);
    axi_lite_write_seq wr = axi_lite_write_seq::type_id::create("wr");
    axi_lite_read_seq  rd = axi_lite_read_seq::type_id::create("rd");
    if (!wr.randomize() with { addr == local::addr; data[0] == local::data; })
      `uvm_fatal("XBAR", "randomization failed")
    wr.start(master_sqr(m));
    if (!rd.randomize() with { addr == local::addr; chk_data == 1; exp_data[0] == local::data; })
      `uvm_fatal("XBAR", "randomization failed")
    rd.start(master_sqr(m));
  endtask
endclass : axi_crossbar_base_test

// Master 0 -> RAM 0 (0x0000_1000), master 1 -> RAM 1 (0x8000_2000)
class axi_crossbar_basic_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_basic_test)
  function new(string name = "axi_crossbar_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(0, 32'h0000_1000, 32'h1111_2222);
    wr_rd(1, 32'h8000_2000, 32'h3333_4444);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_basic_test

// Master 0 -> RAM 1 (0x8000_1000), master 1 -> RAM 0 (0x0000_2000)
class axi_crossbar_cross_traffic_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_cross_traffic_test)
  function new(string name = "axi_crossbar_cross_traffic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(0, 32'h8000_1000, 32'hAAAA_BBBB);
    wr_rd(1, 32'h0000_2000, 32'hCCCC_DDDD);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_cross_traffic_test

// Ca hai master chay dong thoi, xen ke giua hai RAM
class axi_crossbar_concurrent_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_concurrent_test)
  function new(string name = "axi_crossbar_concurrent_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fork
      for (int i = 0; i < 4; i++)
        wr_rd(0, (i % 2 == 0) ? (32'h0000_1000 + i*4) : (32'h8000_1000 + i*4), 32'hA000_0000 + i);
      for (int i = 0; i < 4; i++)
        wr_rd(1, (i % 2 == 0) ? (32'h8000_2000 + i*4) : (32'h0000_2000 + i*4), 32'hB000_0000 + i);
    join
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_concurrent_test

// Truy cap ngoai ca hai vung tu ca hai master: ghi mot word, doc don
// va doc burst; crossbar tra DECERR (o moi beat doc) va khong
// chuyen gi xuong slave
class axi_crossbar_decerr_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_decerr_test)
  function new(string name = "axi_crossbar_decerr_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
    foreach (env_cfg.master_cfg[i]) env_cfg.master_cfg[i].rready_backpressure_pct = 40;
  endfunction
  task dec(int unsigned m, bit [31:0] a, int unsigned l);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
    if (!wr.randomize() with { addr == a; len == 0; size == 2; burst == AXI_BURST_INCR; chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
      `uvm_fatal("XBAR", "randomization failed")
    wr.start(master_sqr(m));
    if (!rd.randomize() with { addr == a; len == l; size == 2; burst == AXI_BURST_INCR; chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
      `uvm_fatal("XBAR", "randomization failed")
    rd.start(master_sqr(m));
  endtask
  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(0, 32'h0000_1100, 32'h600D_0000);
    wr_rd(1, 32'h8000_1100, 32'h600D_0001);
    fork
      begin dec(0, 32'h4000_0000, 0); dec(0, 32'h4000_0100, 3); dec(0, 32'h0001_0000, 7); end
      begin dec(1, 32'h4000_1000, 3); dec(1, 32'hC000_0000, 0); dec(1, 32'h8001_0000, 15); end
    join
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_decerr_test

// Test bat loi: burst ghi 4 beat ngoai ca hai vung. Response decode
// error cua axi_crossbar_wr duoc bat khi bo giai ma dia chi nhan AW
// (m_rc_valid), khong phu thuoc du lieu ghi, nen BVALID bat len
// truoc khi WLAST duoc nhan (IHI 0022E A3.3.1: response ghi phai di
// sau transfer du lieu ghi cuoi cung)
class axi_crossbar_decerr_burst_write_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_decerr_burst_write_test)
  function new(string name = "axi_crossbar_decerr_burst_write_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_BEFORE_WLAST");
    super.build_phase(phase);
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction
  virtual task run_phase(uvm_phase phase);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    phase.raise_objection(this);
    #50ns;
    wr_rd(0, 32'h0000_1100, 32'h600D_0000);
    if (!wr.randomize() with { addr == 32'h4000_0100; len == 3; size == 2; burst == AXI_BURST_INCR; chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
      `uvm_fatal("XBAR", "randomization failed")
    wr.start(master_sqr(0));
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_decerr_burst_write_test

// Test bat loi: doc mot beat ngoai ca hai vung, roi doc binh thuong
// tu cung master. axi_crossbar_addr khong dem transaction decode error
// la da bat dau (trans_start van bang 0) nhung lai dem luc no xong
// (s_cpl_valid), nen trans_count_reg tran xuong duoi 0, trans_limit giu bat va
// cong do khong bao gio nhan them dia chi nao giai ma toi slave: ARVALID
// doi ARREADY cho toi handshake timeout cua checker
class axi_crossbar_decerr_lockup_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_decerr_lockup_test)
  function new(string name = "axi_crossbar_decerr_lockup_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "AR_TIMEOUT");
    super.build_phase(phase);
  endfunction
  virtual function void configure_env();
    super.configure_env();
    env_cfg.expect_okay_resp = 0;
  endfunction
  virtual task run_phase(uvm_phase phase);
    axi_master_read_seq rd = axi_master_read_seq::type_id::create("rd");
    phase.raise_objection(this);
    #50ns;
    wr_rd(0, 32'h0000_1100, 32'h600D_0000);
    if (!rd.randomize() with { addr == 32'h4000_0000; len == 0; size == 2; burst == AXI_BURST_INCR; chk_resp == 1; exp_resp == AXI_RESP_DECERR; })
      `uvm_fatal("XBAR", "randomization failed")
    rd.start(master_sqr(0));
    fork
      wr_rd(0, 32'h0000_1104, 32'h600D_0002);   // khong bao gio xong
      #15us;
    join_any
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_decerr_lockup_test

// Traffic dong thoi nang cua VIP: ca hai master chay burst constrained-random
// (moi loai burst va size, 16 ID, nhieu outstanding) cung luc,
// moi master trong mot cua so 4KB cua moi RAM, nen chung tranh nhau cung cong
// slave; co back-pressure BREADY / RREADY, khoang WVALID va do tre response cua slave
class axi_crossbar_burst_stress_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_burst_stress_test)
  function new(string name = "axi_crossbar_burst_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void configure_env();
    super.configure_env();
    foreach (env_cfg.master_cfg[i]) begin
      env_cfg.master_cfg[i].bready_backpressure_pct = 30;
      env_cfg.master_cfg[i].rready_backpressure_pct = 30;
      env_cfg.master_cfg[i].wvalid_gap_pct          = 20;
    end
    foreach (env_cfg.slave_cfg[i]) env_cfg.slave_cfg[i].max_resp_delay = 4;
  endfunction
  task traffic(int unsigned m, bit [31:0] b);
    axi_random_burst_seq seq = axi_random_burst_seq::type_id::create($sformatf("stress%0d", m));
    if (!seq.randomize() with { num_txn == 150; base == b; window == 4096; max_len == 31; num_ids == 16; random_attr == 1; })
      `uvm_fatal("XBAR", "randomization failed")
    seq.start(master_sqr(m));
  endtask
  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fork
      begin traffic(0, 32'h0000_4000); traffic(0, 32'h8000_6000); end
      begin traffic(1, 32'h8000_4000); traffic(1, 32'h0000_6000); end
      begin #2us; traffic(0, 32'h0000_8000); end
      begin #2us; traffic(1, 32'h0000_9000); end
    join
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_crossbar_burst_stress_test

`include "axi_generic_tests.sv"

// Cac test generic cua VIP tren ca hai master, moi RAM mot cua so 4KB
class axi_crossbar_vip_base_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_vip_base_test)
  function new(string name = "axi_crossbar_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    addr_lo     = 32'h0000_4000;
    mem_windows = '{32'h0000_4000, 32'h8000_4000};
    rand_interleave = 0;   // du lieu doc xen ke bi dinh tuyen sai (axi_crossbar_interleave_test)
  endfunction
endclass
// Test bat loi: VIP slave tra du lieu doc cua cac ID khac nhau xen ke
// (AXI4 cho phep); ca hai master doc ca hai RAM cung luc.
// Crossbar giao cac beat xen ke cho sai master, roi ngung
// nhan dia chi doc va giu RREADY thap tren cac cong master cua no
class axi_crossbar_interleave_test extends axi_crossbar_base_test;
  `uvm_component_utils(axi_crossbar_interleave_test)
  function new(string name = "axi_crossbar_interleave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "RID_MATCH,SCB_FAIL,AR_TIMEOUT,R_TIMEOUT");
    uvm_config_db#(int unsigned)::set(null, "*", "vip_slave_reorder", 2);
    super.build_phase(phase);
  endfunction
  task reads(int unsigned m, bit [31:0] b);
    axi_random_burst_seq seq = axi_random_burst_seq::type_id::create($sformatf("rd%0d", m));
    if (!seq.randomize() with { num_txn == 30; base == b; window == 1024; max_len == 7; num_ids == 16; write_pct == 0; })
      `uvm_fatal("XBAR", "randomization failed")
    seq.start(master_sqr(m));
  endtask
  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fork
      reads(0, 32'h0000_4000);
      reads(1, 32'h8000_4000);
      reads(0, 32'h8000_5000);
      reads(1, 32'h0000_5000);
    join_none
    #30us;   // cac lenh doc bi dinh tuyen sai khong bao gio xong
    phase.drop_objection(this);
  endtask
endclass

`VIP_TEST_ON(axi_crossbar_vip_rand_test,   axi_rand_test_m,   axi_crossbar_vip_base_test)
`VIP_TEST_ON(axi_crossbar_vip_stress_test, axi_stress_test_m, axi_crossbar_vip_base_test)

`endif
