// Testbench cho EF_GPIO8_AHBL cua Efabless.

`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import ahb_pkg::*;
`include "ahb_tb_harness.sv"

`include "ahb_gpio_efabless_tests.sv"

module tb_ahb_gpio_efabless;
  bit clk;
  bit resetn;

  // clock, reset (30 ns), config_db va run_test: ahb_tb_harness
  ahb_if ahb_vif(clk, resetn);
  ahb_tb_harness #(.RESET_NS(30)) harness (.hclk(clk), .hresetn(resetn), .bus(ahb_vif));

  wire [7:0] io_out;
  wire [7:0] io_oe;
  wire [7:0] io_in = io_out ^ 8'h55;

  wire [31:0] dut_hrdata;
  wire        dut_hreadyout;

  assign ahb_vif.HRDATA = dut_hrdata;
  assign ahb_vif.HREADY = dut_hreadyout;
  assign ahb_vif.HRESP  = 1'b0;

  EF_GPIO8_AHBL u_gpio (
    .HCLK      (clk),
    .HRESETn   (resetn),
    .HWRITE    (ahb_vif.HWRITE),
    .HWDATA    (ahb_vif.HWDATA),
    .HADDR     (ahb_vif.HADDR),
    .HTRANS    (ahb_vif.HTRANS),
    .HSEL      (1'b1),
    .HREADY    (ahb_vif.HREADY),
    .HREADYOUT (dut_hreadyout),
    .HRDATA    (dut_hrdata),
    .IRQ       (),
    .io_in     (io_in),
    .io_out    (io_out),
    .io_oe     (io_oe)
  );

endmodule
