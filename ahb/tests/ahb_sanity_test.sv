`ifndef AHB_SANITY_TEST_SV
`define AHB_SANITY_TEST_SV

// Test sanity AHB: ghi/doc lai hai word o dia chi biet chac la tot
// (scoreboard kiem tra)
class ahb_sanity_test extends ahb_base_test;
  `uvm_component_utils(ahb_sanity_test)

  function new(string name = "ahb_sanity_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    `uvm_info("TEST", "=== AHB Sanity Test: Basic Write/Read ===", UVM_LOW)
    write_reg(32'h0000_0000, 32'h1234_5678);
    send_read(32'h0000_0000);
    write_reg(32'h0000_0004, 32'hABCD_EF01);
    send_read(32'h0000_0004);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif // AHB_SANITY_TEST_SV
