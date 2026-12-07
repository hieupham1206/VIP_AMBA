// Cac test cho axi_ram cua A. Forencich.

`ifndef AXI_RAM_TESTS_SV
`define AXI_RAM_TESTS_SV

`include "axi_base_test.sv"

// Sequence 1: 4 lenh ghi mot word (ID 0-3), roi 4 lenh doc
class axi_ram_basic_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_ram_basic_seq)
  function new(string name = "axi_ram_basic_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    for (int i = 0; i < 4; i++)
      `uvm_do_with(wr, { id == i; addr == 32'h1000 + i * 4; len == 0; size == 2; delay == 0;
                         data[0] == 32'hA0B0_C0D0 + i; strb[0] == 4'hF; })
    for (int i = 0; i < 4; i++)
      `uvm_do_with(rd, { id == i; addr == 32'h1000 + i * 4; len == 0; size == 2; delay == 0; })
  endtask
endclass : axi_ram_basic_seq

// Sequence 2: burst INCR4, INCR16 va WRAP4, moi burst ghi roi doc lai
class axi_ram_burst_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_ram_burst_seq)
  function new(string name = "axi_ram_burst_seq");
    super.new(name);
  endfunction

  task wr_rd(bit [3:0] tid, bit [31:0] a, bit [7:0] n, axi_burst_e b, bit [31:0] d[$]);
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    `uvm_do_with(wr, { id == tid; addr == a; len == n; size == 2; burst == b; delay == 0;
                       foreach (data[k]) data[k] == d[k]; foreach (strb[k]) strb[k] == 4'hF; })
    `uvm_do_with(rd, { id == tid; addr == a; len == n; size == 2; burst == b; delay == 0; })
  endtask

  virtual task body();
    bit [31:0] d16[$];
    for (int k = 0; k < 16; k++) d16.push_back(32'hCAFE_0000 + k);
    wr_rd(1, 32'h2000, 3,  AXI_BURST_INCR, {32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h4444_4444});
    wr_rd(2, 32'h2100, 15, AXI_BURST_INCR, d16);
    wr_rd(3, 32'h2208, 3,  AXI_BURST_WRAP, {32'hAAAA_0001, 32'hAAAA_0002, 32'hAAAA_0003, 32'hAAAA_0004});  // quay vong trong 0x2200-0x220F
  endtask
endclass : axi_ram_burst_seq

// Sequence 3: byte enable: 0x11223344, roi chi byte 0 va byte 2 -> 0x11CC33AA
class axi_ram_wstrb_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_ram_wstrb_seq)
  function new(string name = "axi_ram_wstrb_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    `uvm_do_with(wr, { id == 0; addr == 32'h3000; len == 0; size == 2; delay == 0; data[0] == 32'h1122_3344; strb[0] == 4'b1111; })
    `uvm_do_with(wr, { id == 0; addr == 32'h3000; len == 0; size == 2; delay == 0; data[0] == 32'h0000_00AA; strb[0] == 4'b0001; })
    `uvm_do_with(wr, { id == 0; addr == 32'h3000; len == 0; size == 2; delay == 0; data[0] == 32'h00CC_0000; strb[0] == 4'b0100; })
    `uvm_do_with(rd, { id == 0; addr == 32'h3000; len == 0; size == 2; delay == 0;
                       chk_data == 1; exp_data[0] == 32'h11CC_33AA; })
  endtask
endclass : axi_ram_wstrb_seq

// Sequence 4: bon burst ghi 8 beat lien tiep, roi bon lenh doc
class axi_ram_pipelined_stress_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_ram_pipelined_stress_seq)
  function new(string name = "axi_ram_pipelined_stress_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    for (int b = 0; b < 4; b++)
      `uvm_do_with(wr, { id == b; addr == 32'h4000 + b * 32; len == 7; size == 2; delay == 0;
                         foreach (data[k]) data[k] == 32'hB000_0000 + (b << 8) + k; foreach (strb[k]) strb[k] == 4'hF; })
    for (int b = 0; b < 4; b++)
      `uvm_do_with(rd, { id == b; addr == 32'h4000 + b * 32; len == 7; size == 2; delay == 0; })
  endtask
endclass : axi_ram_pipelined_stress_seq

// Sequence 5: 20 burst INCR ngau nhien 1-4 word (ID va dia chi ngau nhien),
// moi burst ghi roi doc lai
class axi_ram_random_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_ram_random_seq)
  function new(string name = "axi_ram_random_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    for (int iter = 0; iter < 20; iter++) begin
      bit [31:0] a = $urandom_range(0, 127) * 16;
      bit [7:0]  n = $urandom_range(0, 3);
      bit [3:0]  t = $urandom_range(0, 7);
      `uvm_do_with(wr, { id == t; addr == a; len == n; size == 2; delay == 0; foreach (strb[k]) strb[k] == 4'hF; })
      `uvm_do_with(rd, { id == t; addr == a; len == n; size == 2; delay == 0; })
    end
  endtask
endclass : axi_ram_random_seq

// Cac class test: moi class chay mot sequence o tren tren master 0
class axi_ram_test_base extends axi_base_test;
  `uvm_component_utils(axi_ram_test_base)
  function new(string name = "axi_ram_test_base", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function uvm_sequence_base scenario();
    return null;
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_sequence_base seq = scenario();
    phase.raise_objection(this);
    #50ns;
    seq.start(master_sqr());
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

class axi_ram_basic_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_basic_test)
  function new(string name = "axi_ram_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function uvm_sequence_base scenario();
    return axi_ram_basic_seq::type_id::create("seq");
  endfunction
endclass

class axi_ram_burst_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_burst_test)
  function new(string name = "axi_ram_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function uvm_sequence_base scenario();
    return axi_ram_burst_seq::type_id::create("seq");
  endfunction
endclass

class axi_ram_wstrb_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_wstrb_test)
  function new(string name = "axi_ram_wstrb_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function uvm_sequence_base scenario();
    return axi_ram_wstrb_seq::type_id::create("seq");
  endfunction
endclass

class axi_ram_pipelined_stress_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_pipelined_stress_test)
  function new(string name = "axi_ram_pipelined_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function uvm_sequence_base scenario();
    return axi_ram_pipelined_stress_seq::type_id::create("seq");
  endfunction
endclass

class axi_ram_random_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_random_test)
  function new(string name = "axi_ram_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function uvm_sequence_base scenario();
    return axi_ram_random_seq::type_id::create("seq");
  endfunction
endclass

`include "axi_generic_tests.sv"

// axi_ram ho tro burst FIXED va INCR: burst WRAP bi tinh dia chi nhu INCR
// (dia chi beat sau la addr + 2^AxSIZE, khong quay vong o bien)
class axi_ram_stress_test extends axi_stress_test;
  `uvm_component_utils(axi_ram_stress_test)
  function new(string name = "axi_ram_stress_test", uvm_component parent = null);
    super.new(name, parent);
    wrap_en = 0;  run_vseq = 0;
    num_trans = 1000;   // truong hop B bi giu trong luc lenh ghi tiep theo xong hiem khi xay ra
  endfunction
endclass

// Test bat loi: burst WRAP4 bat dau o giua block 16 byte cua no,
// doc lai bang mot burst INCR ca block; scoreboard (tinh dia chi theo A3.4.1)
// bao cac byte ma RAM ghi vuot qua bien quay vong
class axi_ram_wrap_test extends axi_ram_test_base;
  `uvm_component_utils(axi_ram_wrap_test)
  function new(string name = "axi_ram_wrap_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL");
    super.build_phase(phase);
  endfunction
  virtual task run_phase(uvm_phase phase);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
    phase.raise_objection(this);
    #50ns;
    if (!wr.randomize() with { addr == 32'h3008; len == 3; size == 2; burst == AXI_BURST_WRAP; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    if (!rd.randomize() with { addr == 32'h3000; len == 3; size == 2; burst == AXI_BURST_INCR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rd.start(master_sqr());
    #100ns;
    phase.drop_objection(this);
  endtask
endclass
// Test random generic cua VIP; khong co burst WRAP (xem axi_ram_wrap_test)
class axi_ram_vip_base_test extends axi_base_test;
  `uvm_component_utils(axi_ram_vip_base_test)
  function new(string name = "axi_ram_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    rand_wrap = 0;
  endfunction
endclass
`VIP_TEST_ON(axi_ram_vip_rand_test, axi_rand_test_m, axi_ram_vip_base_test)

`endif // AXI_RAM_TESTS_SV
