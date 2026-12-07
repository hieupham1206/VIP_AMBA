`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;
`include "apb_tb_harness.sv"

`include "apb_pwm_tests.sv"

module tb_apb_pwm;
  logic pclk;
  logic presetn;

  // clock, reset, config_db va run_test: apb_tb_harness
  apb_if vif(pclk, presetn);
  apb_tb_harness harness (.pclk(pclk), .presetn(presetn), .bus(vif));

  wire [7:0] pwm_out;

  APB_PWM u_pwm (
    .PCLK      (pclk),
    .PRESETn   (presetn),
    .PADDR     (vif.PADDR),
    .PSEL      (vif.PSEL),
    .PENABLE   (vif.PENABLE),
    .PWRITE    (vif.PWRITE),
    .PWDATA    (vif.PWDATA),
    .PREADY    (vif.PREADY),
    .PRDATA    (vif.PRDATA),
    .PSLAVEERR (vif.PSLVERR),
    .PWM       (pwm_out)
  );

endmodule
