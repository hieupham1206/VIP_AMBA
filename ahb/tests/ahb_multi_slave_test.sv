`ifndef AHB_MULTI_SLAVE_TEST_SV
`define AHB_MULTI_SLAVE_TEST_SV

// Burst ngau nhien co chu ky BUSY rai tren hai slave sau decoder
// (tb_ahb_multi). Ca hai slave deu chen wait state ngau nhien, nen master
// phai theo HREADYOUT cua slave dang giu tung data phase.
class ahb_multi_slave_test extends ahb_base_test;
  `uvm_component_utils(ahb_multi_slave_test)

  function new(string name = "ahb_multi_slave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_topology();
    env_cfg.num_masters = 1;
    env_cfg.num_slaves  = 2;
  endfunction

  virtual function void configure_env();
    env_cfg.master_cfg[0].vif_name = "m_vif";
    foreach (env_cfg.slave_cfg[i]) begin
      env_cfg.slave_cfg[i].vif_name       = $sformatf("s%0d_vif", i);
      env_cfg.slave_cfg[i].is_active      = UVM_ACTIVE;
      env_cfg.slave_cfg[i].max_resp_delay = 2;
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_random_burst_seq seq = ahb_random_burst_seq::type_id::create("seq");
    phase.raise_objection(this);
    #50ns;
    seq.bases = '{32'h0000_0400, 32'h0000_1400};   // moi slave mot cua so
    if (!seq.randomize() with { num_bursts == 120; })
      `uvm_fatal("TEST", "Randomization failed")
    seq.start(master_sqr());
    #200ns;
    phase.drop_objection(this);
  endtask

  // ca hai slave deu phai co transfer
  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    foreach (env.slave_agt[i])
      if (env.slave_agt[i].driver.mem.size() == 0)
        `uvm_error("TEST", $sformatf("Slave %0d received no write", i))
  endfunction
endclass

// Register layer tren he hai slave: register block nam o slave 1
`include "../../common/vip_test_reg_block.svh"

class ahb_multi_ral_test extends ahb_multi_slave_test;
  `uvm_component_utils(ahb_multi_ral_test)

  vip_test_reg_block model;

  function new(string name = "ahb_multi_ral_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // ahb_base_test tao adapter va predictor tuong minh
  virtual function uvm_reg_block create_regmodel();
    model = vip_test_reg_block::type_id::create("model");
    model.build('h1200);
    return model;
  endfunction

  virtual task run_phase(uvm_phase phase);
    vip_ral_suite_seq suite = vip_ral_suite_seq::type_id::create("suite");
    phase.raise_objection(this);
    #50ns;
    suite.model = model;
    suite.start(null);
    #100ns;
    phase.drop_objection(this);
  endtask

  // chi slave 1 co thanh ghi
  virtual function void check_phase(uvm_phase phase);
    if (env.slave_agt[1].driver.mem.size() == 0)
      `uvm_error("TEST", "Slave 1 received no write")
  endfunction
endclass
`endif
