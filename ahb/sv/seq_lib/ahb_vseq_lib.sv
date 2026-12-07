`ifndef AHB_VSEQ_LIB_SV
`define AHB_VSEQ_LIB_SV

// Lop co so cua cac virtual sequence AHB (chay tren env.vsqr), giong VIP APB va
// AXI: cung cap sequencer cua cac agent master va slave active.
class ahb_virtual_base_seq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(ahb_virtual_base_seq)

  ahb_virtual_sequencer vsqr;

  function new(string name = "ahb_virtual_base_seq");
    super.new(name);
  endfunction

  virtual task pre_body();
    if (!$cast(vsqr, m_sequencer))
      `uvm_fatal(get_type_name(), "Virtual sequence must be started on ahb_virtual_sequencer")
  endtask
endclass : ahb_virtual_base_seq

// Virtual sequence cho regression (master 0): cac sequence thao tac va kich ban
// trong thu vien, moi cai chay voi inline constraint, trong [base : base+0x3FF]
class ahb_regression_vseq extends ahb_virtual_base_seq;
  `uvm_object_utils(ahb_regression_vseq)

  bit [31:0] base = 32'h0000_0000;   // can 1KB

  function new(string name = "ahb_regression_vseq");
    super.new(name);
  endfunction

  virtual task body();
    ahb_master_write_read_seq wr_rd;
    ahb_burst_seq             burst;
    ahb_random_burst_seq      rnd;
    ahb_master_addr_sweep_seq sweep;
    ahb_burst_e               kinds[] = '{AHB_SINGLE, AHB_INCR, AHB_INCR4, AHB_WRAP4, AHB_INCR8, AHB_WRAP8, AHB_INCR16, AHB_WRAP16};

    // ghi / doc lai co tu kiem tra: word, halfword, byte; pattern toan 1 va toan 0
    `uvm_do_on_with(wr_rd, vsqr.master_sqr[0], { addr == base;      data == 32'hDEAD_BEEF; size == AHB_SIZE_32; })
    `uvm_do_on_with(wr_rd, vsqr.master_sqr[0], { addr == base + 6;  data == 32'h0000_A55A; size == AHB_SIZE_16; })
    `uvm_do_on_with(wr_rd, vsqr.master_sqr[0], { addr == base + 9;  data == 32'h0000_00C3; size == AHB_SIZE_8; })
    `uvm_do_on_with(wr_rd, vsqr.master_sqr[0], { addr == base + 12; data == 32'hFFFF_FFFF; })
    `uvm_do_on_with(wr_rd, vsqr.master_sqr[0], { addr == base + 16; data == 0; })

    // moi loai burst, ghi roi doc lai (sequence tra ve du lieu doc)
    foreach (kinds[k]) begin
      `uvm_do_on_with(burst, vsqr.master_sqr[0], { start_addr == base + 32'h100 + k * 64; burst == kinds[k];
                                                   size == AHB_SIZE_32; direction == AHB_WRITE; num_beats == 5; })
      `uvm_do_on_with(burst, vsqr.master_sqr[0], { start_addr == base + 32'h100 + k * 64; burst == kinds[k];
                                                   size == AHB_SIZE_32; direction == AHB_READ; num_beats == 5; })
    end

    // burst constrained-random co chu ky BUSY, sau do duyet bo nho
    `uvm_create_on(rnd, vsqr.master_sqr[0])
    rnd.bases = '{base};
    `uvm_rand_send_with(rnd, { num_bursts == 30; window == 512; })
    `uvm_do_on_with(sweep, vsqr.master_sqr[0], { start_addr == base + 32'h300; end_addr == base + 32'h33F; check == 1; })
  endtask
endclass : ahb_regression_vseq

`endif // AHB_VSEQ_LIB_SV
