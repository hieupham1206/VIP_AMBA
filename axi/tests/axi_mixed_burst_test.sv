`ifndef AXI_MIXED_BURST_TEST_SV
`define AXI_MIXED_BURST_TEST_SV

class axi_mixed_burst_vseq extends axi_virtual_base_seq;
  `uvm_object_utils(axi_mixed_burst_vseq)

  function new(string name = "axi_mixed_burst_vseq");
    super.new(name);
  endfunction

  task body();
    axi_master_sanity_seq m_sanity;
    axi_wrap_seq m_wrap;
    axi_exclusive_seq m_excl;
    axi_master_ooo_seq m_ooo;

    super.body();
    // Burst INCR, burst WRAP, mot cap exclusive, roi cac lenh ghi phat lien tiep
    m_sanity = axi_master_sanity_seq::type_id::create("m_sanity");
    m_sanity.start(m_seqr, this);
    m_wrap = axi_wrap_seq::type_id::create("m_wrap");
    assert(m_wrap.randomize());
    m_wrap.start(m_seqr, this);
    m_excl = axi_exclusive_seq::type_id::create("m_excl");
    assert(m_excl.randomize());
    m_excl.start(m_seqr, this);
    m_ooo = axi_master_ooo_seq::type_id::create("m_ooo");
    m_ooo.start(m_seqr, this);
  endtask
endclass

class axi_mixed_burst_test extends axi_base_test;
  `uvm_component_utils(axi_mixed_burst_test)

  function new(string name = "axi_mixed_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_mixed_burst_vseq vseq;
    phase.raise_objection(this);
    vseq = axi_mixed_burst_vseq::type_id::create("vseq");
    vseq.start(env.vsqr);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
