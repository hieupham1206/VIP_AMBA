`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;
`include "apb_tb_harness.sv"

`include "apb_uart_roalogic_tests.sv"

module tb_apb_uart_roalogic;
  logic pclk;
  logic presetn;

  // clock, reset, config_db va run_test: apb_tb_harness
  apb_if vif(pclk, presetn);
  apb_tb_harness harness (.pclk(pclk), .presetn(presetn), .bus(vif));

  wire uart_tx;
  wire uart_rx = uart_tx; // loopback
  wire [7:0] prdata_uart;

  apb_uart16550 #(
    .FIFO_DEPTH(16)
  ) u_uart (
    .PRESETn   (presetn),
    .PCLK      (pclk),
    .PSEL      (vif.PSEL),
    .PENABLE   (vif.PENABLE),
    .PADDR     (vif.PADDR[4:2]),
    .PWRITE    (vif.PWRITE),
    .PWDATA    (vif.PWDATA[7:0]),
    .PRDATA    (prdata_uart),
    .PREADY    (vif.PREADY),
    .PSLVERR   (vif.PSLVERR),
    .sin_i     (uart_rx),
    .sout_o    (uart_tx),
    .cts_ni    (1'b0),
    .dsr_ni    (1'b0),
    .dcd_ni    (1'b0),
    .ri_ni     (1'b1),
    .rts_no    (),
    .dtr_no    (),
    .out1_no   (),
    .out2_no   (),
    .txrdy_no  (),
    .rxrdy_no  (),
    .baudout_no(),
    .intr_o    ()
  );

  assign vif.PRDATA = (|$isunknown(prdata_uart)) ? 32'h0000_0000 : {24'd0, prdata_uart};

endmodule
