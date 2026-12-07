// Cac virtual sequence APB.

`ifndef APB_VSEQ_LIB_SV
`define APB_VSEQ_LIB_SV

// Virtual sequence co so
class apb_virtual_base_seq extends uvm_sequence #(uvm_sequence_item);

  `uvm_object_utils(apb_virtual_base_seq)

  // Handle virtual sequencer
  apb_virtual_sequencer vsqr;

  function new(string name = "apb_virtual_base_seq");
    super.new(name);
  endfunction

  virtual task pre_body();
    if (!$cast(vsqr, m_sequencer))
      `uvm_fatal(get_type_name(), "Cast to virtual sequencer failed")
  endtask

endclass : apb_virtual_base_seq

// Virtual sequence ghi-doc nhieu master: moi master ghi va doc lai
// num_trans_per_master word trong cua so 4KB cua minh, chay song song
class apb_multi_master_wr_rd_vseq extends apb_virtual_base_seq;

  `uvm_object_utils(apb_multi_master_wr_rd_vseq)

  int unsigned num_trans_per_master = 10;

  function new(string name = "apb_multi_master_wr_rd_vseq");
    super.new(name);
  endfunction

  virtual task body();
    `uvm_info(get_type_name(), $sformatf("Running multi-master WR/RD with %0d masters",
              vsqr.master_sqr.size()), UVM_MEDIUM)
    foreach (vsqr.master_sqr[i]) begin
      automatic int m = i;
      fork
        for (int t = 0; t < num_trans_per_master; t++) begin
          apb_master_write_read_seq wr_rd;
          `uvm_do_on_with(wr_rd, vsqr.master_sqr[m], { addr == m * 32'h1000 + t * 4; data == (m << 16) | t; })
        end
      join_none
    end
    wait fork;
  endtask

endclass : apb_multi_master_wr_rd_vseq

// Virtual sequence regression day du (master 0): cac sequence thao tac va
// kich ban trong thu vien, moi cai chay voi inline constraint
class apb_regression_vseq extends apb_virtual_base_seq;

  `uvm_object_utils(apb_regression_vseq)

  function new(string name = "apb_regression_vseq");
    super.new(name);
  endfunction

  virtual task body();
    apb_master_single_write_seq wr_seq;
    apb_master_single_read_seq  rd_seq;
    apb_master_burst_write_seq  burst_wr_seq;
    apb_master_burst_read_seq   burst_rd_seq;
    apb_master_random_seq       rand_seq;
    apb_master_back2back_seq    b2b_seq;
    apb_master_addr_sweep_seq   sweep_seq;
    apb_master_write_read_seq   wr_rd_seq;

    `uvm_info(get_type_name(), "Starting regression virtual sequence", UVM_LOW)
    if (vsqr.master_sqr.size() == 0)
      `uvm_fatal(get_type_name(), "No master sequencers available")

    // 1. Ghi/doc don, sequence tu kiem tra
    `uvm_do_on_with(wr_seq, vsqr.master_sqr[0], { addr == 0; data == 32'hDEAD_BEEF; })
    `uvm_do_on_with(rd_seq, vsqr.master_sqr[0], { addr == 0; exp_data == 32'hDEAD_BEEF; exp_mask == '1; })

    // Pattern du lieu: toan 1, toan 0 (ghi + doc lai, tu kiem tra)
    `uvm_do_on_with(wr_rd_seq, vsqr.master_sqr[0], { addr == 4; data == '1; })
    `uvm_do_on_with(wr_rd_seq, vsqr.master_sqr[0], { addr == 8; data == 0; })

    // 2. Ghi/doc burst
    `uvm_do_on_with(burst_wr_seq, vsqr.master_sqr[0], { start_addr == 32'h100; burst_len == 8; data_pattern == 32'hCAFE_0000; })
    `uvm_do_on_with(burst_rd_seq, vsqr.master_sqr[0], { start_addr == 32'h100; burst_len == 8; })

    // 3. Transfer lien tiep
    `uvm_do_on_with(b2b_seq, vsqr.master_sqr[0], { start_addr == 32'h200; num_trans == 10; })

    // 4. Sequence ngau nhien
    `uvm_do_on_with(rand_seq, vsqr.master_sqr[0], { num_trans == 20; addr_lo == 0; addr_hi == 32'hFFF; })

    // 5. Quet dia chi
    `uvm_do_on_with(sweep_seq, vsqr.master_sqr[0], { start_addr == 0; end_addr == 32'h3F; })

    `uvm_info(get_type_name(), "Regression virtual sequence complete", UVM_LOW)
  endtask

endclass : apb_regression_vseq

`endif // APB_VSEQ_LIB_SV
