`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;
`include "apb_tb_harness.sv"

`include "apb_mux_tests.sv"

module tb_apb_mux;
  logic pclk;
  logic presetn;

  // clock, reset, config_db va run_test: apb_tb_harness
  apb_if vif(pclk, presetn);
  apb_tb_harness harness (.pclk(pclk), .presetn(presetn), .bus(vif));

  wire        slv_psel    [2];
  wire [31:0] slv_prdata  [2];
  wire        slv_pready  [2];
  wire        slv_pslverr [2];

  logic [31:0] slv_addr [2];
  logic [31:0] slv_mask [2];

  initial begin
    slv_addr[0] = 32'h0000_0000;
    slv_mask[0] = 32'hFFFF_F000;
    slv_addr[1] = 32'h0000_1000;
    slv_mask[1] = 32'hFFFF_F000;
  end

  apb_mux #(
    .PADDR_SIZE(32),
    .PDATA_SIZE(32),
    .SLAVES(2)
  ) u_mux (
    .PRESETn     (presetn),
    .PCLK        (pclk),

    .MST_PSEL    (vif.PSEL),
    .MST_PADDR   (vif.PADDR),
    .MST_PRDATA  (vif.PRDATA),
    .MST_PREADY  (vif.PREADY),
    .MST_PSLVERR (vif.PSLVERR),

    .slv_addr    (slv_addr),
    .slv_mask    (slv_mask),
    .SLV_PSEL    (slv_psel),
    .SLV_PRDATA  (slv_prdata),
    .SLV_PREADY  (slv_pready),
    .SLV_PSLVERR (slv_pslverr)
  );

  // Noi slave 0 vao APB GPIO
  wire [31:0] gpio_o;
  apb_gpio #(
    .PDATA_SIZE(32)
  ) u_gpio (
    .PRESETn   (presetn),
    .PCLK      (pclk),
    .PSEL      (slv_psel[0]),
    .PENABLE   (vif.PENABLE),
    .PADDR     (vif.PADDR[5:2]),
    .PWRITE    (vif.PWRITE),
    .PSTRB     (vif.PSTRB),
    .PWDATA    (vif.PWDATA),
    .PRDATA    (slv_prdata[0]),
    .PREADY    (slv_pready[0]),
    .PSLVERR   (slv_pslverr[0]),
    .gpio_i    (32'h0),
    .gpio_o    (gpio_o),
    .gpio_oe   (),
    .irq_o     ()
  );

  // Noi co dinh slave 1
  assign slv_prdata[1]  = 32'h0;
  assign slv_pready[1]  = 1'b1;
  assign slv_pslverr[1] = 1'b0;

endmodule
