`ifndef AXI_VSEQ_LIB_SV
`define AXI_VSEQ_LIB_SV

class axi_virtual_base_seq extends uvm_sequence #(uvm_sequence_item);

  axi_virtual_sequencer vsqr;
  axi_master_sequencer  m_seqr;
  axi_slave_sequencer   s_seqr;

  `uvm_object_utils(axi_virtual_base_seq)

  function new(string name = "axi_virtual_base_seq");
    super.new(name);
  endfunction

  task body();
    if (!$cast(vsqr, m_sequencer)) begin
      `uvm_fatal("VSEQ", "Virtual sequence must be started on axi_virtual_sequencer")
    end
    m_seqr = vsqr.master_sqr[0];
    s_seqr = vsqr.slave_sqr[0];
  endtask

endclass : axi_virtual_base_seq

class axi_vseq_sanity extends axi_virtual_base_seq;

  `uvm_object_utils(axi_vseq_sanity)

  function new(string name = "axi_vseq_sanity");
    super.new(name);
  endfunction

  task body();
    axi_master_sanity_seq  m_seq;
    
    super.body();
    
    m_seq = axi_master_sanity_seq::type_id::create("m_seq");
    m_seq.start(m_seqr, this);
  endtask

endclass : axi_vseq_sanity

// Virtual sequence cho regression (master 0): cac sequence thao tac va kich
// ban trong thu vien, moi cai chay voi inline constraint, trong block 4KB
// tai base
class axi_regression_vseq extends axi_virtual_base_seq;
  `uvm_object_utils(axi_regression_vseq)

  bit [31:0] base = 32'h0000_3000;   // can 4KB

  function new(string name = "axi_regression_vseq");
    super.new(name);
  endfunction

  task body();
    axi_master_write_read_seq wr_rd;
    axi_master_write_seq      wr;
    axi_master_read_seq       rd;
    axi_random_burst_seq      rnd;
    super.body();
    // ghi / doc lai co tu kiem tra: word don, toan 1 / toan 0, INCR8, WRAP4, FIXED4
    `uvm_do_on_with(wr_rd, m_seqr, { addr == base;        len == 0; data[0] == 32'hDEAD_BEEF; })
    `uvm_do_on_with(wr_rd, m_seqr, { addr == base + 4;    len == 0; data[0] == 32'hFFFF_FFFF; })
    `uvm_do_on_with(wr_rd, m_seqr, { addr == base + 8;    len == 0; data[0] == 0; })
    `uvm_do_on_with(wr_rd, m_seqr, { addr == base + 'h40; len == 7; burst == AXI_BURST_INCR; })
    `uvm_do_on_with(wr_rd, m_seqr, { addr == base + 'h88; len == 3; burst == AXI_BURST_WRAP; })
    // burst INCR narrow (theo byte), roi doc ca do rong cung cac word do
    `uvm_do_on_with(wr, m_seqr, { addr == base + 'h101; len == 6; size == 0; delay == 0; })
    `uvm_do_on_with(rd, m_seqr, { addr == base + 'h100; len == 1; size == 2; delay == 0; })
    // burst constrained-random, nhieu outstanding, trong 1KB dau cua block
    `uvm_do_on_with(rnd, m_seqr, { num_txn == 40; base == local::base; window == 1024; max_len == 15; })
  endtask
endclass : axi_regression_vseq

class axi_vseq_exclusive extends axi_virtual_base_seq;

  `uvm_object_utils(axi_vseq_exclusive)

  function new(string name = "axi_vseq_exclusive");
    super.new(name);
  endfunction

  task body();
    axi_exclusive_seq  m_seq;
    
    super.body();
    
    m_seq = axi_exclusive_seq::type_id::create("m_seq");
    m_seq.start(m_seqr, this);
  endtask

endclass : axi_vseq_exclusive

`endif
