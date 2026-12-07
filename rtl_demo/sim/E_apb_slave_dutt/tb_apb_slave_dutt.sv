// Testbench cho slave APB cua D. Panchal (co loi san).

`timescale 1ns/1ps
`include "apb_tb_harness.sv"

package apb_slave_dutt_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_base_test.sv"
  `include "apb_slave_dutt_tests.sv"
endpackage : apb_slave_dutt_test_pkg

module tb_apb_slave_dutt;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_slave_dutt_test_pkg::*;

  logic PCLK;
  logic PRESETn;

  // Clock 100 MHz, reset (25 ns), config_db va run_test: apb_tb_harness
  apb_if apb_bus(PCLK, PRESETn);
  apb_tb_harness #(.RESET_NS(25)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_bus));

  wire [7:0] dut_prdata;
  assign apb_bus.PRDATA = {24'h000000, dut_prdata};

  // Tao instance slave APB cua DuttPanchal
  apb_slave u_slave (
    .PCLK    (apb_bus.PCLK),
    .RSTN    (apb_bus.PRESETn),
    .PWRITE  (apb_bus.PWRITE),
    .PSEL    (apb_bus.PSEL[0]),
    .PENABLE (apb_bus.PENABLE),
    .PADDR   (apb_bus.PADDR[7:0]),
    .PWDATA  (apb_bus.PWDATA[7:0]),
    .PREADY  (apb_bus.PREADY),
    .PRDATA  (dut_prdata),
    .PSLVERR (apb_bus.PSLVERR)
  );

endmodule
