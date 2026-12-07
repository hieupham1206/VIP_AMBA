// Cac test cho timer EF_TCC32 cua Efabless.

`ifndef APB_TIMER_EFABLESS_TESTS_SV
`define APB_TIMER_EFABLESS_TESTS_SV
`include "apb_base_test.sv"

class apb_timer_efabless_base_test extends apb_base_test;
  `uvm_component_utils(apb_timer_efabless_base_test)
  function new(string name = "apb_timer_efabless_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction
endclass

// Ghi / doc lai PERIOD va COUNTER_MATCH
class apb_timer_efabless_basic_test extends apb_timer_efabless_base_test;
  `uvm_component_utils(apb_timer_efabless_basic_test)
  function new(string name = "apb_timer_efabless_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(32'h0004, 32'h0000_FFFF);  check_reg(32'h0004, 32'h0000_FFFF);
    write_reg(32'h000C, 32'h0000_1234);  check_reg(32'h000C, 32'h0000_1234);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Period 30, match 15, bat timer; doc gia tri timer va counter
class apb_timer_efabless_compare_test extends apb_timer_efabless_base_test;
  `uvm_component_utils(apb_timer_efabless_compare_test)
  function new(string name = "apb_timer_efabless_compare_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0004, 32'd30);
    write_reg(32'h000C, 32'd15);
    write_reg(32'h0010, 32'h0000_0003);   // CONTROL: en + tmr_en
    read_reg(32'h0010, rdata);
    `uvm_info(get_type_name(), $sformatf("CONTROL_REG reads: 0x%08h", rdata), UVM_LOW)
    #400ns;
    read_reg(32'h0000, rdata);
    `uvm_info(get_type_name(), $sformatf("TIMER_REG reads: 0x%08h", rdata), UVM_LOW)
    read_reg(32'h0008, rdata);
    `uvm_info(get_type_name(), $sformatf("COUNTER_REG reads: 0x%08h", rdata), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass

// Interrupt mask, status raw / masked, clear
class apb_timer_efabless_irq_test extends apb_timer_efabless_base_test;
  `uvm_component_utils(apb_timer_efabless_irq_test)
  function new(string name = "apb_timer_efabless_irq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0F08, 32'h0000_0007);   // IM
    read_reg(32'h0F08, rdata);
    `uvm_info(get_type_name(), $sformatf("IM_REG reads: 0x%08h", rdata), UVM_LOW)
    read_reg(32'h0F04, rdata);            // RIS
    `uvm_info(get_type_name(), $sformatf("RIS_REG reads: 0x%08h", rdata), UVM_LOW)
    read_reg(32'h0F0C, rdata);            // MIS
    `uvm_info(get_type_name(), $sformatf("MIS_REG reads: 0x%08h", rdata), UVM_LOW)
    write_reg(32'h0F00, 32'h0000_0007);   // ICR
    read_reg(32'h0F04, rdata);
    `uvm_info(get_type_name(), $sformatf("After ICR, RIS_REG reads: 0x%08h", rdata), UVM_LOW)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
