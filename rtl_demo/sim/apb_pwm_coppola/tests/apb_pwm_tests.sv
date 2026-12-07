// Cac test cho APB_PWM cua S. Coppola.

`ifndef APB_PWM_TESTS_SV
`define APB_PWM_TESTS_SV
`include "apb_base_test.sv"

class apb_pwm_base_test extends apb_base_test;
  `uvm_component_utils(apb_pwm_base_test)
  function new(string name = "apb_pwm_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction
endclass

// Ghi va doc lai tung thanh ghi
class apb_pwm_basic_test extends apb_pwm_base_test;
  `uvm_component_utils(apb_pwm_basic_test)
  function new(string name = "apb_pwm_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(32'h0000_0000, 32'd100);  check_reg(32'h0000_0000, 32'd100);
    write_reg(32'h0000_0004, 32'd50);   check_reg(32'h0000_0004, 32'd50);
    write_reg(32'h0000_0008, 32'hAA);   check_reg(32'h0000_0008, 32'hAA);
    write_reg(32'h0000_000C, 32'd1);    check_reg(32'h0000_000C, 32'd1);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Duty cycle 25 / 50 / 75 % voi period 20
class apb_pwm_duty_test extends apb_pwm_base_test;
  `uvm_component_utils(apb_pwm_duty_test)
  function new(string name = "apb_pwm_duty_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0000_0000, 32'd20);
    write_reg(32'h0000_0008, 32'hFF);
    write_reg(32'h0000_000C, 32'd1);
    write_reg(32'h0000_0004, 32'd5);   #300ns;
    write_reg(32'h0000_0004, 32'd10);  #300ns;
    write_reg(32'h0000_0004, 32'd15);  #300ns;
    read_reg(32'h0000_0004, rdata);
    `uvm_info(get_type_name(), $sformatf("Pulse register reads: %0d", rdata), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass

// Tat, roi truy cap thanh ghi khong co trong map (nhanh default)
class apb_pwm_enable_test extends apb_pwm_base_test;
  `uvm_component_utils(apb_pwm_enable_test)
  function new(string name = "apb_pwm_enable_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0000_000C, 32'd0);
    read_reg(32'h0000_000C, rdata);
    if (rdata === 32'd0)
      `uvm_info(get_type_name(), "PWM successfully disabled (reads 0)", UVM_LOW)
    read_reg(32'h0000_0014, rdata);
    `uvm_info(get_type_name(), $sformatf("Default address 0x14 reads: 0x%08h", rdata), UVM_LOW)
    write_reg(32'h0000_0014, 32'hDEADBEEF);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
