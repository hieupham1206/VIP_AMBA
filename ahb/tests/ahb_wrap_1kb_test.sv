`ifndef AHB_WRAP_1KB_TEST_SV
`define AHB_WRAP_1KB_TEST_SV

class ahb_wrap_1kb_test extends ahb_base_test;
  `uvm_component_utils(ahb_wrap_1kb_test)

  function new(string name = "ahb_wrap_1kb_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Pha 2 la test loi: burst co y vuot bien 1KB va protocol checker
  // phai bat duoc
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "BURST_1KB_BOUNDARY");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_master_single_write_seq m_write;
    ahb_master_wrap_seq         m_wrap;
    ahb_cross_1kb_seq           m_1kb;

    phase.raise_objection(this);

    m_wrap = ahb_master_wrap_seq::type_id::create("m_wrap");
    if (!m_wrap.randomize() with { burst_type == AHB_WRAP8; })
      `uvm_error("TEST", "Randomization failed")
    m_wrap.start(env.master_agt[0].sequencer);

    // burst vuot bien 1KB: mong doi BURST_1KB_BOUNDARY
    m_1kb = ahb_cross_1kb_seq::type_id::create("m_1kb");
    m_1kb.start(env.master_agt[0].sequencer);

    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
