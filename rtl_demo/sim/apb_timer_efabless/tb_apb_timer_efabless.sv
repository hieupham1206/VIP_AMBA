`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;
`include "apb_tb_harness.sv"

`include "apb_timer_efabless_tests.sv"

module tb_apb_timer_efabless;
  logic pclk;
  logic presetn;

  // clock, reset, config_db va run_test: apb_tb_harness
  apb_if vif(pclk, presetn);
  apb_tb_harness harness (.pclk(pclk), .presetn(presetn), .bus(vif));

  EF_TCC32_apb u_timer (
    .ext_clk  (pclk),
    .PCLK     (pclk),
    .PRESETn  (presetn),
    .PADDR    (vif.PADDR),
    .PWRITE   (vif.PWRITE),
    .PSEL     (vif.PSEL),
    .PENABLE  (vif.PENABLE),
    .PWDATA   (vif.PWDATA),
    .PRDATA   (vif.PRDATA),
    .PREADY   (vif.PREADY),
    .irq      ()
  );

  assign vif.PSLVERR = 1'b0;

endmodule
