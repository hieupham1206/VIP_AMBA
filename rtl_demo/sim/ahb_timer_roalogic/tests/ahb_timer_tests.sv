// Cac test cho ahb3lite_timer cua Roa Logic.
`ifndef AHB_TIMER_TESTS_SV
`define AHB_TIMER_TESTS_SV
`include "ahb_base_test.sv"

// Ghi va doc lai PRESCALE (0x00) va IENABLE (0x0C)
class ahb_timer_basic_test extends ahb_base_test;
  `uvm_component_utils(ahb_timer_basic_test)
  function new(string name = "ahb_timer_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000, 32'h0000_000F);
    send_read(32'h0000);
    write_reg(32'h000C, 32'h0000_0003);
    send_read(32'h000C);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Prescale 1, TIMECMP = 30, bat interrupt; doc thanh ghi sau 500 ns
class ahb_timer_compare_test extends ahb_base_test;
  `uvm_component_utils(ahb_timer_compare_test)
  function new(string name = "ahb_timer_compare_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000, 32'h0000_0001);
    write_reg(32'h0018, 32'd30);
    write_reg(32'h000C, 32'd1);
    #500ns;
    send_read(32'h0018);
    send_read(32'h0000);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi / doc lai IENABLE
class ahb_timer_irq_test extends ahb_base_test;
  `uvm_component_utils(ahb_timer_irq_test)
  function new(string name = "ahb_timer_irq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h000C, 32'h0000_0001);
    send_read(32'h000C);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
