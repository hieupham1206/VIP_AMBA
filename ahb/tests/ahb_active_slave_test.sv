`ifndef AHB_ACTIVE_SLAVE_TEST_SV
`define AHB_ACTIVE_SLAVE_TEST_SV

// Test slave active AHB (VIP master <-> VIP slave active, khong co RTL):
// sequence nhieu size, mot burst WRAP4 va doc lai cac word cua no
class ahb_active_slave_test extends ahb_base_test;
  `uvm_component_utils(ahb_active_slave_test)

  function new(string name = "ahb_active_slave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    env_cfg.slave_cfg[0].is_active      = UVM_ACTIVE;
    env_cfg.slave_cfg[0].max_resp_delay = 0;
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_multi_size_seq  multi_seq = ahb_multi_size_seq::type_id::create("multi_seq");
    ahb_master_wrap_seq wrap_seq  = ahb_master_wrap_seq::type_id::create("wrap_seq");
    phase.raise_objection(this);
    #50ns;
    multi_seq.start(master_sqr());
    if (!wrap_seq.randomize() with { burst_type == AHB_WRAP4; write_type == AHB_WRITE; start_addr == 32'h0000_0600; })
      `uvm_error("TEST", "Randomization failed")
    wrap_seq.start(master_sqr());
    for (int i = 0; i < 4; i++) send_read(32'h0000_0600 + i*4);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif // AHB_ACTIVE_SLAVE_TEST_SV
