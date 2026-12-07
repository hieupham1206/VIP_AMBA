`ifndef AHB_BUGGY_SLAVE_TEST_SV
`define AHB_BUGGY_SLAVE_TEST_SV

class ahb_buggy_slave_test extends ahb_base_test;
  `uvm_component_utils(ahb_buggy_slave_test)

  function new(string name = "ahb_buggy_slave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Chay tren ahb_slave_buggy (tb_top chon):
  //   #2 du lieu doc sai o 0x10        -> SCB_DATA_MISMATCH
  //   #3 ERROR 1 chu ky o 0x20         -> ERROR_CYCLE1 (checker) + AHB_SCB_RESP
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH,ERROR_CYCLE1,AHB_SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_master_incr_burst_seq burst_seq;
    phase.raise_objection(this);
    #50ns;
    // 1. ghi / doc binh thuong o 0x0
    write_reg(32'h0, 32'hA1B2C3D4);
    send_read(32'h0);
    // 2. du lieu bi sai o 0x10
    write_reg(32'h10, 32'h11223344);
    send_read(32'h10);
    // 3. ERROR 1 chu ky o 0x20 (vi pham giao thuc)
    send_read(32'h20);
    // 4. burst INCR (cho coverage)
    burst_seq = ahb_master_incr_burst_seq::type_id::create("burst_seq");
    if (!burst_seq.randomize() with { length == 4; start_addr == 32'h100; write_type == AHB_WRITE; })
      `uvm_error("TEST", "Randomization fail")
    burst_seq.start(master_sqr());
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif // AHB_BUGGY_SLAVE_TEST_SV
