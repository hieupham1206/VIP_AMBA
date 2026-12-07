// Cac test cho ahb3lite_sram1rw cua Roa Logic (kich thuoc transfer va loai burst).
`ifndef AHB_MEMORY_TESTS_SV
`define AHB_MEMORY_TESTS_SV
`include "ahb_base_test.sv"

class ahb_memory_basic_test extends ahb_base_test;
  `uvm_component_utils(ahb_memory_basic_test)
  function new(string name = "ahb_memory_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0010, 32'hA5A5_1234);
    send_read(32'h0010);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Transfer 8/16/32 bit (ahb_multi_size_seq)
class ahb_memory_sizes_test extends ahb_base_test;
  `uvm_component_utils(ahb_memory_sizes_test)
  function new(string name = "ahb_memory_sizes_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_multi_size_seq mseq = ahb_multi_size_seq::type_id::create("mseq");
    phase.raise_objection(this);
    #50ns;
    mseq.start(master_sqr());
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Burst INCR 4 word
class ahb_memory_burst_test extends ahb_base_test;
  `uvm_component_utils(ahb_memory_burst_test)
  function new(string name = "ahb_memory_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_master_incr_burst_seq bseq = ahb_master_incr_burst_seq::type_id::create("bseq");
    phase.raise_objection(this);
    #50ns;
    if (!bseq.randomize() with { start_addr == 32'h0000_0080; length == 4; write_type == AHB_WRITE; })
      `uvm_fatal(get_type_name(), "randomization failed")
    bseq.start(master_sqr());
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
// Ham dung chung: mot burst AHB co chu ky BUSY truoc cac beat SEQ
class ahb_memory_burst_base_test extends ahb_base_test;
  `uvm_component_utils(ahb_memory_burst_base_test)
  function new(string name = "ahb_memory_burst_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task burst(bit [31:0] a, ahb_burst_e b, ahb_size_e sz, ahb_direction_e dir, int unsigned beats = 1, int unsigned busy = 1);
    ahb_burst_seq seq = ahb_burst_seq::type_id::create("burst");
    if (!seq.randomize() with { start_addr == a; burst == b; size == sz; direction == dir; max_busy == busy;
                                (b == AHB_INCR) -> num_beats == local::beats; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  // RAM giu X cho toi khi duoc ghi: ghi word tren [a, a + n)
  task fill(bit [31:0] a, int unsigned n);
    for (int unsigned o = 0; o < n; o += 4) burst(a + o, AHB_SINGLE, AHB_SIZE_32, AHB_WRITE);
  endtask
endclass

// 600 transfer ngau nhien trong cua so 512 byte: SINGLE va burst INCR hai beat
// size byte, halfword va word o moi dia chi hop le, chieu ngau nhien,
// khong co chu ky BUSY. Lenh doc trung vao byte da ghi truoc do bang size va
// lane khac; scoreboard kiem tra tung byte. Burst dai hon, chu ky BUSY va
// burst WRAP do cac test bat loi ben duoi phu
class ahb_memory_rand_xfer_test extends ahb_memory_burst_base_test;
  `uvm_component_utils(ahb_memory_rand_xfer_test)
  function new(string name = "ahb_memory_rand_xfer_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fill(32'h0, 512);
    repeat (600) begin
      ahb_size_e      sz  = ahb_size_e'($urandom_range(0, 2));
      int unsigned    n   = $urandom_range(1, 2);
      bit [31:0]      a   = $urandom_range(0, 512 / (1 << sz) - n) * (1 << sz);
      ahb_direction_e dir = $urandom_range(1) ? AHB_WRITE : AHB_READ;
      burst(a, (n == 1 && $urandom_range(1)) ? AHB_SINGLE : AHB_INCR, sz, dir, n, 0);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Test bat loi: ghi burst INCR8 theo word len vung du lieu da biet, roi doc
// lai bang cac transfer don. Tu beat SEQ thu hai tro di, ahb3lite_sram1rw
// lay dia chi RAM tu dia chi no du doan cho beat tiep theo
// (raddr = nxt_adr, waddr <= raddr), nen beat 2..7 bi luu cao hon mot word
// so voi HADDR cua chung (beat 7 roi ra sau burst) va word cua beat 2 giu
// gia tri cu. Doc lai bang burst cung dang thi che mat su lech nay, doc don
// thi lo ra
class ahb_memory_incr_offset_test extends ahb_memory_burst_base_test;
  `uvm_component_utils(ahb_memory_incr_offset_test)
  function new(string name = "ahb_memory_incr_offset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fill(32'h200, 64);
    burst(32'h200, AHB_INCR8, AHB_SIZE_32, AHB_WRITE, 1, 0);
    for (int unsigned o = 0; o < 64; o += 4) burst(32'h200 + o, AHB_SINGLE, AHB_SIZE_32, AHB_READ);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Test bat loi: WRAP16 theo word, WRAP4 theo halfword va WRAP8 theo byte,
// moi burst bat dau o giua block wrap cua no, ghi roi doc lai.
// Voi beat SEQ, ahb3lite_sram1rw lay dia chi ghi tu dia chi no du doan cho
// beat tiep theo, nen o diem quay vong mot beat bi ghi vao sai
// o nho (cung loi voi burst word WRAP4 / WRAP8)
class ahb_memory_wrap_size_test extends ahb_memory_burst_base_test;
  `uvm_component_utils(ahb_memory_wrap_size_test)
  function new(string name = "ahb_memory_wrap_size_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fill(32'h100, 128);
    burst(32'h0128, AHB_WRAP16, AHB_SIZE_32, AHB_WRITE);   // block 0x100-0x13F
    burst(32'h0128, AHB_WRAP16, AHB_SIZE_32, AHB_READ);
    burst(32'h0146, AHB_WRAP4,  AHB_SIZE_16, AHB_WRITE);   // block 0x140-0x147
    burst(32'h0146, AHB_WRAP4,  AHB_SIZE_16, AHB_READ);
    burst(32'h0153, AHB_WRAP8,  AHB_SIZE_8,  AHB_WRITE);   // block 0x150-0x157
    burst(32'h0153, AHB_WRAP8,  AHB_SIZE_8,  AHB_READ);
    burst(32'h0164, AHB_WRAP8,  AHB_SIZE_16, AHB_WRITE);   // block 0x160-0x16F
    burst(32'h0164, AHB_WRAP8,  AHB_SIZE_16, AHB_READ);
    burst(32'h0179, AHB_WRAP16, AHB_SIZE_8,  AHB_WRITE);   // block 0x170-0x17F
    burst(32'h0179, AHB_WRAP16, AHB_SIZE_8,  AHB_READ);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Test bat loi: chu ky BUSY trong burst ghi INCR hai beat, roi doc
// don. ahb3lite_sram1rw khong coi BUSY la chu ky non-sequential
// (was_ahb_noseq), nen beat SEQ di sau chu ky BUSY lay dia chi du doan
// cua beat tiep theo va bi ghi lech di mot beat
class ahb_memory_busy_test extends ahb_memory_burst_base_test;
  `uvm_component_utils(ahb_memory_busy_test)
  function new(string name = "ahb_memory_busy_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    fill(32'h300, 256);
    for (int unsigned i = 0; i < 20; i++) burst(32'h300 + i * 12, AHB_INCR, AHB_SIZE_32, AHB_WRITE, 2, 3);
    for (int unsigned o = 0; o < 256; o += 4) burst(32'h300 + o, AHB_SINGLE, AHB_SIZE_32, AHB_READ, 1, 0);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`include "ahb_generic_tests.sv"

// Cac test generic cua VIP (moi loai burst va size, co chu ky BUSY): gap
// loi dia chi burst cua SRAM (xem cac test bat loi o tren)
class ahb_memory_vip_base_test extends ahb_base_test;
  `uvm_component_utils(ahb_memory_vip_base_test)
  function new(string name = "ahb_memory_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction
endclass
`VIP_TEST_ON(ahb_memory_vip_rand_test,   ahb_rand_test_m,   ahb_memory_vip_base_test)
`VIP_TEST_ON(ahb_memory_vip_stress_test, ahb_stress_test_m, ahb_memory_vip_base_test)

`endif
