`ifndef AHB_MULTI_SIZE_SEQ_SV
`define AHB_MULTI_SIZE_SEQ_SV

// Sequence ghi/doc nhieu kich thuoc cho AHB
// Chay transfer HSIZE_8, HSIZE_16, HSIZE_32, cac size tron lan lien tiep
// va mot burst INCR4; ghep tu cac sequence thao tac trong thu vien.

class ahb_multi_size_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_multi_size_seq)

  function new(string name = "ahb_multi_size_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] base_addr;

    `uvm_info(get_type_name(), "=== Multi-Size Transfer Sequence ===", UVM_LOW)

    // Pha 1-3: ghi word, halfword va byte roi doc lai
    base_addr = 32'h0000_0100;
    for (int i = 0; i < 4; i++) do_single_write(base_addr + i*4, $urandom(), AHB_SIZE_32);
    for (int i = 0; i < 4; i++) do_single_read(base_addr + i*4, AHB_SIZE_32);
    base_addr = 32'h0000_0200;
    for (int i = 0; i < 4; i++) do_single_write(base_addr + i*2, $urandom(), AHB_SIZE_16);
    for (int i = 0; i < 4; i++) do_single_read(base_addr + i*2, AHB_SIZE_16);
    base_addr = 32'h0000_0300;
    for (int i = 0; i < 8; i++) do_single_write(base_addr + i, $urandom(), AHB_SIZE_8);
    for (int i = 0; i < 8; i++) do_single_read(base_addr + i, AHB_SIZE_8);

    // Pha 4: cac size tron lan lien tiep
    base_addr = 32'h0000_0400;
    do_single_write(base_addr,     32'hAABBCCDD, AHB_SIZE_32);
    do_single_write(base_addr + 4, 32'h0000_1122, AHB_SIZE_16);
    do_single_write(base_addr + 6, 32'h0000_0033, AHB_SIZE_8);
    do_single_read(base_addr,     AHB_SIZE_32);
    do_single_read(base_addr + 4, AHB_SIZE_16);
    do_single_read(base_addr + 6, AHB_SIZE_8);

    // Pha 5: ghi burst INCR4 roi doc lai
    do_incr4(32'h0000_0500, AHB_WRITE);
    do_incr4(32'h0000_0500, AHB_READ);

    `uvm_info(get_type_name(), "=== Multi-Size Sequence Complete ===", UVM_LOW)
  endtask

  virtual task do_single_write(bit [31:0] a, bit [31:0] d, ahb_size_e sz);
    ahb_master_single_write_seq wr;
    `uvm_do_with(wr, { addr == a; data == d; size == sz; delay == 0; })
  endtask

  virtual task do_single_read(bit [31:0] a, ahb_size_e sz);
    ahb_master_single_read_seq rd;
    `uvm_do_with(rd, { addr == a; size == sz; delay == 0; })
  endtask

  virtual task do_incr4(bit [31:0] a, ahb_direction_e wr);
    ahb_burst_seq b;
    `uvm_do_with(b, { start_addr == a; burst == AHB_INCR4; size == AHB_SIZE_32; direction == wr; collect_rdata == 0; })
  endtask

endclass : ahb_multi_size_seq

`endif // AHB_MULTI_SIZE_SEQ_SV
