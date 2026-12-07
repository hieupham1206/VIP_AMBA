// Cac test cho ahb3lite_apb_bridge cua Roa Logic.
`ifndef AHB_TO_APB_ROALOGIC_TESTS_SV
`define AHB_TO_APB_ROALOGIC_TESTS_SV
`include "ahb_base_test.sv"

// Ghi va doc lai GPIO DIR (0x04) va OUT (0x08) qua bridge
class ahb_to_apb_roalogic_basic_test extends ahb_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_basic_test)
  function new(string name = "ahb_to_apb_roalogic_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0004, 32'hFFFF_FFFF);
    send_read(32'h0004);
    write_reg(32'h0008, 32'h1234_5678);
    send_read(32'h0008);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi lien tiep, roi doc lien tiep
class ahb_to_apb_roalogic_burst_test extends ahb_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_burst_test)
  function new(string name = "ahb_to_apb_roalogic_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 2; i++) write_reg(32'h0004 + i*4, 32'hB000_0000 + i);
    for (int i = 0; i < 2; i++) send_read(32'h0004 + i*4);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// 10 cap ghi / doc xen ke tren OUT
class ahb_to_apb_roalogic_stress_test extends ahb_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_stress_test)
  function new(string name = "ahb_to_apb_roalogic_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 10; i++) begin
      write_reg(32'h0008, 32'hC000_0000 | ($urandom() & 32'h0FFF_FFFF));
      send_read(32'h0008);
    end
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
// Ham dung chung: mot burst AHB (chu ky BUSY truoc beat SEQ), va mot burst
// ghi roi doc lai cung loai va size
class ahb_to_apb_roalogic_burst_base_test extends ahb_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_burst_base_test)
  function new(string name = "ahb_to_apb_roalogic_burst_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  task burst(bit [31:0] a, ahb_burst_e b, ahb_size_e sz, ahb_direction_e dir, int unsigned beats = 1);
    ahb_burst_seq seq = ahb_burst_seq::type_id::create("burst");
    if (!seq.randomize() with { start_addr == a; burst == b; size == sz; direction == dir; max_busy == 2;
                                (b == AHB_INCR) -> num_beats == local::beats; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  task wr_rd(bit [31:0] a, ahb_burst_e b, ahb_size_e sz, int unsigned beats = 1);
    burst(a, b, sz, AHB_WRITE, beats);
    burst(a, b, sz, AHB_READ, beats);
  endtask
endclass

// Burst moi loai HBURST co chu ky BUSY giua cac beat. Burst ghi chi nam
// trong cac thanh ghi doc / ghi MODE, DIRECTION, OUTPUT (0x00-0x0B)
// va TR_TYPE .. TR_LVL1 (0x10-0x1B); burst nao phu ca INPUT (0x0C) hoac
// TR_STAT (0x1C) thi chi doc. Transfer byte va halfword dung byte lane 0
class ahb_to_apb_roalogic_burst_busy_test extends ahb_to_apb_roalogic_burst_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_burst_busy_test)
  function new(string name = "ahb_to_apb_roalogic_burst_busy_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(32'h0000, AHB_INCR, AHB_SIZE_32, 3);
    wr_rd(32'h0010, AHB_INCR, AHB_SIZE_32, 3);
    wr_rd(32'h0004, AHB_INCR, AHB_SIZE_32, 2);
    wr_rd(32'h0004, AHB_SINGLE, AHB_SIZE_16);
    wr_rd(32'h0008, AHB_SINGLE, AHB_SIZE_8);
    wr_rd(32'h0014, AHB_SINGLE, AHB_SIZE_16);
    burst(32'h0008, AHB_WRAP4,  AHB_SIZE_32, AHB_READ);
    burst(32'h0000, AHB_INCR4,  AHB_SIZE_32, AHB_READ);
    burst(32'h0010, AHB_WRAP8,  AHB_SIZE_32, AHB_READ);
    burst(32'h0000, AHB_INCR8,  AHB_SIZE_32, AHB_READ);
    burst(32'h0004, AHB_WRAP16, AHB_SIZE_32, AHB_READ);
    burst(32'h0000, AHB_INCR16, AHB_SIZE_32, AHB_READ);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Test bat loi: transfer byte va halfword tren byte lane 1-3. Khi
// PDATA_SIZE bang HDATA_SIZE thi byte lane AHB va APB trung nhau,
// nhung bridge dich du lieu ghi sang phai theo byte offset cua HADDR
// (PWDATA <= ahb_hwdata >> data_offset) trong khi PSTRB van chon
// lane goc, va dich du lieu doc sang trai (PRDATA << data_offset): byte
// ghi tren lane 2 hoac 3 la ban dich cua mot lane thap hon va byte
// doc lai lay tu mot lane thap hon
class ahb_to_apb_roalogic_subword_lane_test extends ahb_to_apb_roalogic_burst_base_test;
  `uvm_component_utils(ahb_to_apb_roalogic_subword_lane_test)
  function new(string name = "ahb_to_apb_roalogic_subword_lane_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(32'h0004, AHB_INCR4, AHB_SIZE_8);
    wr_rd(32'h0006, AHB_WRAP4, AHB_SIZE_8);
    wr_rd(32'h0000, AHB_INCR8, AHB_SIZE_8);
    wr_rd(32'h0003, AHB_WRAP8, AHB_SIZE_8);
    wr_rd(32'h0000, AHB_INCR4, AHB_SIZE_16);
    wr_rd(32'h0006, AHB_WRAP4, AHB_SIZE_16);
    wr_rd(32'h0012, AHB_INCR,  AHB_SIZE_16, 5);
    burst(32'h0005, AHB_WRAP16, AHB_SIZE_8,  AHB_READ);
    burst(32'h0000, AHB_INCR16, AHB_SIZE_16, AHB_READ);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
