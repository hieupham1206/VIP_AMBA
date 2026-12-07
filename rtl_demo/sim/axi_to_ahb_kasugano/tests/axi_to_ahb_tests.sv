// Cac test cho bridge AXI->AHB cua KasuganoSoraaa.

`ifndef AXI_TO_AHB_TESTS_SV
`define AXI_TO_AHB_TESTS_SV

`include "axi_base_test.sv"

import ahb_pkg::*;

class axi2ahb_env extends uvm_env;
  `uvm_component_utils(axi2ahb_env)
  axi_env axi_env_i;
  ahb_env ahb_env_i;
  function new(string name = "axi2ahb_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    begin
      axi_env_cfg axi_cfg = axi_env_cfg::type_id::create("axi_cfg");
      ahb_env_cfg ahb_cfg = ahb_env_cfg::type_id::create("ahb_cfg");
      virtual axi_if axi_vif;
      virtual ahb_if ahb_vif;
      if (!uvm_config_db#(virtual axi_if)::get(this, "", "vif", axi_vif))
        `uvm_fatal("NO_VIF", "axi_vif not found")
      if (!uvm_config_db#(virtual ahb_if)::get(this, "", "ahb_vif", ahb_vif))
        `uvm_fatal("NO_VIF", "ahb_vif not found")
        
      axi_cfg.protocol = AXI4;
      axi_cfg.configure(1, 0);
      axi_cfg.has_scoreboard = 1; // BAT SCOREBOARD
      axi_cfg.master_cfg[0].vif = axi_vif;
      begin
        int unsigned bp = 0;
        void'(uvm_config_db#(int unsigned)::get(this, "", "resp_backpressure_pct", bp));
        axi_cfg.master_cfg[0].bready_backpressure_pct = bp;
        axi_cfg.master_cfg[0].rready_backpressure_pct = bp;
        bp = 0;   // WVALID thap giua cac beat cua burst
        void'(uvm_config_db#(int unsigned)::get(this, "", "wvalid_gap_pct", bp));
        axi_cfg.master_cfg[0].wvalid_gap_pct = bp;
      end
      
      ahb_cfg.num_masters = 0;
      ahb_cfg.num_slaves = 1;
      ahb_cfg.configure();
      ahb_cfg.slave_cfg[0].is_active = UVM_ACTIVE;
      ahb_cfg.slave_cfg[0].vif_name = "ahb_vif";
      begin
        int unsigned ws = 0;   // so wait state cua slave AHB (HREADY thap), test dat
        void'(uvm_config_db#(int unsigned)::get(this, "", "ahb_max_wait", ws));
        ahb_cfg.slave_cfg[0].max_resp_delay = ws;
      end
      ahb_cfg.has_scoreboard = 1;

      uvm_config_db#(axi_env_cfg)::set(this, "axi_env_i", "cfg", axi_cfg);
      uvm_config_db#(ahb_env_cfg)::set(this, "ahb_env_i", "cfg", ahb_cfg);
      uvm_config_db#(virtual ahb_if)::set(this, "ahb_env_i.*", "vif", ahb_vif);
    end
    axi_env_i = axi_env::type_id::create("axi_env_i", this);
    ahb_env_i = ahb_env::type_id::create("ahb_env_i", this);
  endfunction
endclass

class axi2ahb_base_test extends uvm_test;
  `uvm_component_utils(axi2ahb_base_test)
  axi2ahb_env env;
  function new(string name = "axi2ahb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = axi2ahb_env::type_id::create("env", this);
  endfunction
  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();
  endfunction
endclass

// Ghi mot word AXI4, roi doc lai va so voi data (dung cac sequence
// cua VIP AXI, chay voi inline constraint). Bus du lieu rong 64 bit:
// word nam tren cac byte lane theo dia chi cua no
task automatic bridge_axi_write(uvm_sequencer #(axi_seq_item) seqr, bit [31:0] addr, bit [31:0] data);
  axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
  if (!wr.randomize() with { addr == local::addr; len == 0; size == 2; delay == 0;
                             data[0] == (64'(local::data) << (8 * (local::addr % 8))); })
    `uvm_fatal("BRIDGE", "randomization failed")
  wr.start(seqr);
endtask

task automatic bridge_axi_read_check(uvm_sequencer #(axi_seq_item) seqr, bit [31:0] addr, bit [31:0] exp_data);
  axi_master_read_seq rd = axi_master_read_seq::type_id::create("rd");
  if (!rd.randomize() with { addr == local::addr; len == 0; size == 2; delay == 0; chk_data == 1;
                             exp_data[0] == (64'(local::exp_data) << (8 * (local::addr % 8))); })
    `uvm_fatal("BRIDGE", "randomization failed")
  rd.start(seqr);
endtask

// Test 1: kiem tra ghi va doc co ban
class axi_to_ahb_basic_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_basic_test)

  function new(string name = "axi_to_ahb_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    `uvm_info(get_type_name(), "=== [TEST 1] Starting AXI-to-AHB Basic Test ===", UVM_LOW)

    // 1. Ghi va doc lai o 0x1000
    `uvm_info(get_type_name(), "Issuing WRITE at 0x1000...", UVM_LOW)
    bridge_axi_write(env.axi_env_i.master_agt[0].sequencer, 32'h0000_1000, 32'hDEAD_BEEF);
    `uvm_info(get_type_name(), "WRITE at 0x1000 complete! Issuing READ...", UVM_LOW)
    bridge_axi_read_check(env.axi_env_i.master_agt[0].sequencer, 32'h0000_1000, 32'hDEAD_BEEF);
    `uvm_info(get_type_name(), "READ at 0x1000 complete!", UVM_LOW)

    // 2. Ghi va doc lai o 0x1008
    bridge_axi_write(env.axi_env_i.master_agt[0].sequencer, 32'h0000_1008, 32'hCAFE_BABE);
    bridge_axi_read_check(env.axi_env_i.master_agt[0].sequencer, 32'h0000_1008, 32'hCAFE_BABE);

    #100ns;
    `uvm_info(get_type_name(), "=== [TEST 1] AXI-to-AHB Basic stimulus completed (verdict: UVM report summary) ===", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_basic_test

// Test 2: stress cac transfer lien tiep
class axi_to_ahb_stress_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_stress_test)

  function new(string name = "axi_to_ahb_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] test_addrs[4] = '{32'h1000, 32'h1008, 32'h1010, 32'h1018};
    bit [31:0] test_data[4]  = '{32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h4444_4444};

    phase.raise_objection(this);
    #50ns;
    `uvm_info(get_type_name(), "=== [TEST 2] Starting AXI-to-AHB Stress Test ===", UVM_LOW)

    for (int i = 0; i < 4; i++) begin
      bridge_axi_write(env.axi_env_i.master_agt[0].sequencer, test_addrs[i], test_data[i]);
      bridge_axi_read_check(env.axi_env_i.master_agt[0].sequencer, test_addrs[i], test_data[i]);
    end

    #100ns;
    `uvm_info(get_type_name(), "=== [TEST 2] AXI-to-AHB Stress stimulus completed (verdict: UVM report summary) ===", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_stress_test

// Test 3: transfer ngau nhien
class axi_to_ahb_random_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_random_test)

  function new(string name = "axi_to_ahb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    `uvm_info(get_type_name(), "=== [TEST 3] Starting AXI-to-AHB Random Test ===", UVM_LOW)

    for (int i = 0; i < 10; i++) begin
      bit [31:0] addr = 32'h1000 + (i * 8);
      bit [31:0] rand_val = $urandom();

      bridge_axi_write(env.axi_env_i.master_agt[0].sequencer, addr, rand_val);
      bridge_axi_read_check(env.axi_env_i.master_agt[0].sequencer, addr, rand_val);
    end

    #100ns;
    `uvm_info(get_type_name(), "=== [TEST 3] AXI-to-AHB Random stimulus completed (verdict: UVM report summary) ===", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_random_test

// Ghi burst INCR4 (ID 1) roi doc lai qua bridge (tu kiem tra)
class axi_to_ahb_burst_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_to_ahb_burst_seq)
  bit [31:0] target_addr;
  function new(string name = "axi_to_ahb_burst_seq"); super.new(name); endfunction
  virtual task body();
    axi_master_write_read_seq wr_rd;
    `uvm_do_with(wr_rd, { id == 1; addr == target_addr; len == 3; size == 2;
                          data[0] == 32'hAAAA_0001; data[1] == 32'hAAAA_0002;
                          data[2] == 32'hAAAA_0003; data[3] == 32'hAAAA_0004; })
  endtask
endclass

// Test 4: kiem tra burst nhieu beat
class axi_to_ahb_burst_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_burst_test)

  function new(string name = "axi_to_ahb_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_to_ahb_burst_seq bseq;
    phase.raise_objection(this);
    #50ns;
    `uvm_info(get_type_name(), "=== [TEST 4] Starting AXI-to-AHB Burst Test ===", UVM_LOW)

    bseq = axi_to_ahb_burst_seq::type_id::create("bseq");
    bseq.target_addr = 32'h0000_1000;
    bseq.start(env.axi_env_i.master_agt[0].sequencer);

    #100ns;
    `uvm_info(get_type_name(), "=== [TEST 4] AXI-to-AHB Burst stimulus completed (verdict: UVM report summary) ===", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_burst_test

// Mot burst AXI4 ghi voi AWVALID khong muon hon WVALID dau tien
// (aw_delay 0), va mot burst doc
task automatic bridge_wr(uvm_sequencer #(axi_seq_item) seqr, int unsigned id, bit [31:0] addr,
                         int unsigned len, int unsigned size, axi_burst_e burst, int unsigned aw_delay = 0);
  axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
  if (!wr.randomize() with { id == local::id; addr == local::addr; len == local::len; size == local::size;
                             burst == local::burst; delay == local::aw_delay; })
    `uvm_fatal("BRIDGE", "randomization failed")
  wr.start(seqr);
endtask

task automatic bridge_rd(uvm_sequencer #(axi_seq_item) seqr, int unsigned id, bit [31:0] addr,
                         int unsigned len, int unsigned size, axi_burst_e burst);
  axi_master_read_seq rd = axi_master_read_seq::type_id::create("rd");
  if (!rd.randomize() with { id == local::id; addr == local::addr; len == local::len; size == local::size;
                             burst == local::burst; delay == 0; })
    `uvm_fatal("BRIDGE", "randomization failed")
  rd.start(seqr);
endtask

// 300 burst, moi lan mot burst, moi burst ghi roi doc lai (scoreboard AXI
// kiem tra tung byte): burst INCR va WRAP 1 toi 16 beat, transfer 8 toi
// 64 bit, dia chi bat dau can theo size trong cua so 1KB, 16 ID;
// BREADY / RREADY giu thap 40% so chu ky. WVALID giu cao suot burst
// ghi (xem axi_to_ahb_wvalid_gap_test). Burst FIXED: xem
// axi_to_ahb_fixed_burst_test
class axi_to_ahb_seq_burst_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_seq_burst_test)
  function new(string name = "axi_to_ahb_seq_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(this, "env", "resp_backpressure_pct", 40);
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    repeat (300) begin
      axi_burst_e  b  = $urandom_range(1) ? AXI_BURST_INCR : AXI_BURST_WRAP;
      int unsigned sz = $urandom_range(0, 3);
      int unsigned l  = (b == AXI_BURST_WRAP) ? (2 ** $urandom_range(1, 4)) - 1 : $urandom_range(0, 15);
      int unsigned id = $urandom_range(0, 15);
      bit [31:0]   a  = 32'h1000 + $urandom_range(0, (1024 - (l + 1) * (1 << sz)) >> sz) * (1 << sz);
      bridge_wr(sqr, id, a, l, sz, b);
      bridge_rd(sqr, id, a, l, sz, b);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_seq_burst_test

// Nhieu transaction outstanding: cac pha gom bon lenh ghi mot beat dong
// thoi (bon ID), roi bon burst doc INCR dong thoi va bon burst doc
// INCR / WRAP dong thoi (ID khac) tren cac vung da ghi;
// scoreboard so tung byte doc ve. Burst ghi dong thoi: xem
// axi_to_ahb_concurrent_wr_burst_test
class axi_to_ahb_outstanding_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_outstanding_test)
  function new(string name = "axi_to_ahb_outstanding_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    repeat (20) begin
      bit [31:0]   a[4];
      int unsigned l[4];
      foreach (a[t]) begin
        l[t] = $urandom_range(0, 15);
        a[t] = 32'h2000 + t * 'h100 + $urandom_range(0, 15 - l[t]) * 8;
      end
      for (int i = 0; i < 16; i++) begin
        foreach (a[t]) fork automatic int k = t; bridge_wr(sqr, k, 32'h2000 + k * 'h100 + i * 8, 0, 3, AXI_BURST_INCR); join_none
        wait fork;
      end
      foreach (a[t]) fork automatic int k = t; bridge_rd(sqr, 4 + k, a[k], l[k], 3, AXI_BURST_INCR); join_none
      wait fork;
      foreach (a[t]) fork automatic int k = t;
        bridge_rd(sqr, 8 + k, a[k], (k % 2) ? (2 ** $urandom_range(1, 4)) - 1 : l[k], 3, (k % 2) ? AXI_BURST_WRAP : AXI_BURST_INCR);
      join_none
      wait fork;
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_outstanding_test

// Test bat loi: AWVALID den sau WVALID ba chu ky. A3.3.1 cho phep du lieu
// ghi den truoc dia chi cua no; bridge lay beat W khi chua co dia chi,
// lenh ghi khong bao gio toi AHB va response B cua no khong bao gio
// ve (B_RESP_TIMEOUT cua AXI checker, 5000 chu ky)
class axi_to_ahb_w_before_aw_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_w_before_aw_test)
  function new(string name = "axi_to_ahb_w_before_aw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    bridge_axi_write(env.axi_env_i.master_agt[0].sequencer, 32'h0000_1000, 32'h600D_0001);
    fork
      bridge_wr(env.axi_env_i.master_agt[0].sequencer, 1, 32'h0000_1008, 0, 3, AXI_BURST_INCR, 3);   // khong bao gio duoc tra loi
      #60us;
    join_any
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_w_before_aw_test

// Test bat loi: phat lenh doc trong khi lenh ghi dang chay (ID khac
// nhau, dia chi khac nhau). Bridge phuc vu lenh ghi; lenh doc khong co du lieu R
// (R_RESP_TIMEOUT cua AXI checker, 5000 chu ky). Lenh ghi phat ra
// trong luc dang doc burst cung mat response B theo cach tuong tu
class axi_to_ahb_wr_rd_overlap_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_wr_rd_overlap_test)
  function new(string name = "axi_to_ahb_wr_rd_overlap_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "R_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    bridge_wr(sqr, 0, 32'h1000, 0, 3, AXI_BURST_INCR);
    fork
      bridge_wr(sqr, 1, 32'h1200, 0, 3, AXI_BURST_INCR);
      bridge_rd(sqr, 2, 32'h1000, 0, 3, AXI_BURST_INCR);   // khong bao gio duoc tra loi
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_wr_rd_overlap_test

// Test bat loi: ghi word vao dia chi khong can theo word.
// AXI cho phep dia chi bat dau khong can (A3.4.1, cac byte phia duoi khong
// duoc ghi); AHB yeu cau HADDR can theo HSIZE (rule ALIGNMENT cua AHB checker).
// Bridge chuyen nguyen dia chi AXI sang
class axi_to_ahb_unaligned_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_unaligned_test)
  function new(string name = "axi_to_ahb_unaligned_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "ALIGNMENT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    bridge_wr(env.axi_env_i.master_agt[0].sequencer, 0, 32'h0000_1002, 0, 2, AXI_BURST_INCR);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_unaligned_test

// Test bat loi: burst FIXED. Ghi FIXED 4 beat roi doc INCR
// cung dia chi: o nho khong giu beat cuoi cung da ghi
// (SCB_FAIL). Doc FIXED 4 beat: bridge tra RLAST ngay o
// beat dau (RLAST_POSITION)
class axi_to_ahb_fixed_burst_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_fixed_burst_test)
  function new(string name = "axi_to_ahb_fixed_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL,RLAST_POSITION");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    bridge_wr(sqr, 1, 32'h1100, 3, 3, AXI_BURST_FIXED);
    bridge_rd(sqr, 1, 32'h1100, 0, 3, AXI_BURST_INCR);
    bridge_wr(sqr, 1, 32'h1200, 0, 3, AXI_BURST_INCR);
    bridge_rd(sqr, 1, 32'h1200, 3, 3, AXI_BURST_FIXED);
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_fixed_burst_test

// Test bat loi: hai burst ghi outstanding cung luc (ID 1
// va 2, hai beat va mot beat). Mot trong hai khong bao gio co response B
// (B_RESP_TIMEOUT cua AXI checker, 5000 chu ky)
class axi_to_ahb_concurrent_wr_burst_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_concurrent_wr_burst_test)
  function new(string name = "axi_to_ahb_concurrent_wr_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    bridge_wr(sqr, 0, 32'h1000, 0, 3, AXI_BURST_INCR);
    fork
      bridge_wr(sqr, 1, 32'h1100, 1, 3, AXI_BURST_INCR);
      bridge_wr(sqr, 2, 32'h1200, 0, 3, AXI_BURST_INCR);
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_concurrent_wr_burst_test

// Slave AHB co 0 toi 3 wait state moi transfer (HREADY thap): 300 transfer
// don va burst INCR / WRAP hai beat, moi lan mot cai, 8 toi 64 bit,
// ghi roi doc lai (scoreboard AXI kiem tra tung byte). Burst dai hon
// co wait state: xem axi_to_ahb_burst_wait_test
class axi_to_ahb_wait_state_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_wait_state_test)
  function new(string name = "axi_to_ahb_wait_state_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(this, "env", "ahb_max_wait", 3);
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    repeat (300) begin
      int unsigned l  = $urandom_range(0, 1);
      axi_burst_e  b  = (l == 1 && $urandom_range(1)) ? AXI_BURST_WRAP : AXI_BURST_INCR;
      int unsigned sz = $urandom_range(0, 3);
      int unsigned id = $urandom_range(0, 15);
      bit [31:0]   a  = 32'h1000 + $urandom_range(0, (1024 >> sz) - 2) * (1 << sz);
      bridge_wr(sqr, id, a, l, sz, b);
      bridge_rd(sqr, id, a, l, sz, b);
    end
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_wait_state_test

// Test bat loi: doc INCR 4 beat trong luc slave AHB chen wait
// state. Bridge tra bon beat R nhung beat cuoi khong co RLAST
// (RLAST_NOT_EARLY) va burst khong bao gio xong (R_RESP_TIMEOUT, 5000
// chu ky). Ghi 4 beat trong cung dieu kien thi khong co response B
class axi_to_ahb_burst_wait_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_burst_wait_test)
  function new(string name = "axi_to_ahb_burst_wait_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(this, "env", "ahb_max_wait", 3);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "RLAST_NOT_EARLY,R_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    bridge_wr(sqr, 0, 32'h1100, 0, 3, AXI_BURST_INCR);
    bridge_rd(sqr, 0, 32'h1100, 0, 3, AXI_BURST_INCR);
    fork
      bridge_rd(sqr, 1, 32'h1100, 3, 3, AXI_BURST_INCR);   // khong bao gio xong
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_burst_wait_test

// Test bat loi: WVALID thap giua cac beat cua burst ghi (A3.2.1
// cho phep master chen khoang nhu vay). Burst INCR 4 beat ghi voi khoang
// truoc moi beat khong co response B (B_RESP_TIMEOUT, 5000 chu ky)
class axi_to_ahb_wvalid_gap_test extends axi2ahb_base_test;
  `uvm_component_utils(axi_to_ahb_wvalid_gap_test)
  function new(string name = "axi_to_ahb_wvalid_gap_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(int unsigned)::set(this, "env", "wvalid_gap_pct", 100);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequencer #(axi_seq_item) sqr;
    phase.raise_objection(this);
    sqr = env.axi_env_i.master_agt[0].sequencer;
    #50ns;
    bridge_wr(sqr, 1, 32'h1100, 0, 3, AXI_BURST_INCR);
    bridge_rd(sqr, 1, 32'h1100, 0, 3, AXI_BURST_INCR);
    fork
      bridge_wr(sqr, 1, 32'h1200, 3, 3, AXI_BURST_INCR);   // khong bao gio duoc tra loi
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_ahb_wvalid_gap_test

`endif
