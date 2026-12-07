// Testbench cho ahb3lite_apb_bridge cua Roa Logic, phia sau la apb_gpio.

`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import ahb_pkg::*;
`include "ahb_tb_harness.sv"
import ahb3lite_pkg::*;

`include "ahb_to_apb_roalogic_tests.sv"

module tb_ahb_to_apb_roalogic;
  bit clk;
  bit resetn;

  // clock, reset (30 ns), config_db va run_test: ahb_tb_harness
  ahb_if ahb_vif(clk, resetn);
  ahb_tb_harness #(.RESET_NS(30)) harness (.hclk(clk), .hresetn(resetn), .bus(ahb_vif));

  wire        psel;
  wire        penable;
  wire [2:0]  pprot;
  wire        pwrite;
  wire [3:0]  pstrb;
  wire [31:0] paddr;
  wire [31:0] pwdata;
  wire [31:0] prdata;
  wire        pready;
  wire        pslverr;

  wire [31:0] dut_hrdata;
  wire        dut_hreadyout;
  wire        dut_hresp;

  assign ahb_vif.HRDATA = dut_hrdata;
  assign ahb_vif.HREADY = dut_hreadyout;
  assign ahb_vif.HRESP  = dut_hresp;

  ahb3lite_apb_bridge #(
    .HADDR_SIZE(32), .HDATA_SIZE(32),
    .PADDR_SIZE(32), .PDATA_SIZE(32),
    .SYNC_DEPTH(3)
  ) u_bridge (
    .HRESETn   (resetn),
    .HCLK      (clk),
    .HSEL      (1'b1),
    .HADDR     (ahb_vif.HADDR),
    .HWDATA    (ahb_vif.HWDATA),
    .HRDATA    (dut_hrdata),
    .HWRITE    (ahb_vif.HWRITE),
    .HSIZE     (ahb_vif.HSIZE),
    .HBURST    (ahb_vif.HBURST),
    .HPROT     (ahb_vif.HPROT),
    .HTRANS    (ahb_vif.HTRANS),
    .HMASTLOCK (1'b0),
    .HREADYOUT (dut_hreadyout),
    .HREADY    (ahb_vif.HREADY),
    .HRESP     (dut_hresp),

    .PRESETn   (resetn),
    .PCLK      (clk),
    .PSEL      (psel),
    .PENABLE   (penable),
    .PPROT     (pprot),
    .PWRITE    (pwrite),
    .PSTRB     (pstrb),
    .PADDR     (paddr),
    .PWDATA    (pwdata),
    .PRDATA    (prdata),
    .PREADY    (pready),
    .PSLVERR   (pslverr)
  );

  wire [31:0] gpio_o;
  wire [31:0] gpio_oe;

  apb_gpio #(
    .PDATA_SIZE(32)
  ) u_gpio (
    .PRESETn   (resetn),
    .PCLK      (clk),
    .PSEL      (psel),
    .PENABLE   (penable),
    .PWRITE    (pwrite),
    .PSTRB     (pstrb),
    .PADDR     (paddr[5:2]),
    .PWDATA    (pwdata),
    .PRDATA    (prdata),
    .PREADY    (pready),
    .PSLVERR   (pslverr),
    .gpio_i    (gpio_o),
    .gpio_o    (gpio_o),
    .gpio_oe   (gpio_oe),
    .irq_o     ()
  );

endmodule
