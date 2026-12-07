`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;
`include "apb_tb_harness.sv"

`include "apb_spi_tests.sv"

module tb_apb_spi;
  logic pclk;
  logic presetn;

  // clock, reset, config_db va run_test: apb_tb_harness
  apb_if vif(pclk, presetn);
  apb_tb_harness harness (.pclk(pclk), .presetn(presetn), .bus(vif));

  wire mosi, sclk, ss;
  wire miso = mosi; // loopback
  wire [7:0] prdata_spi;

  spi_core #(
    .ADDR_WIDTH(3),
    .DATA_WIDTH(8)
  ) u_spi (
    .PCLK                    (pclk),
    .PRESET_n                (presetn),
    .PADDR_i                 (vif.PADDR[4:2]),
    .PWRITE_i                (vif.PWRITE),
    .PSEL_i                  (vif.PSEL),
    .PENABLE_i               (vif.PENABLE),
    .PWDATA_i                (vif.PWDATA[7:0]),
    .miso_i                  (miso),
    .spi_mode_i              (2'b00),
    .PRDATA_o                (prdata_spi),
    .PREADY_o                (vif.PREADY),
    .PSLVERR_o               (vif.PSLVERR),
    .ss_o                    (ss),
    .sclk_o                  (sclk),
    .spi_interrupt_request_o (),
    .mosi_o                  (mosi)
  );

  assign vif.PRDATA = {24'b0, prdata_spi};

endmodule
