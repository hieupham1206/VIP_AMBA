// Testbench cho ahb3lite_sram1rw cua Roa Logic.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

// Package VIP
import ahb_pkg::*;
`include "ahb_tb_harness.sv"
import ahb3lite_pkg::*;

`include "ahb_sram_tests.sv"

module tb_ahb_sram;

  logic HCLK;
  logic HRESETn;

  // clock, reset, config_db va run_test: ahb_tb_harness
  // Tao instance interface AHB-Lite
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(20)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Day noi cho DUT
  wire [31:0] dut_hrdata;
  wire        dut_hreadyout;
  wire        dut_hresp;

  // Noi output cua DUT len bus cua interface
  assign vif.HRDATA = dut_hrdata;
  assign vif.HREADY = dut_hreadyout;
  assign vif.HRESP  = dut_hresp;

  // Tao instance DUT SRAM AHB3-Lite ma nguon mo cua Roa Logic
  ahb3lite_sram1rw #(
    .MEM_SIZE          (0),
    .MEM_DEPTH         (1024),
    .HADDR_SIZE        (16),
    .HDATA_SIZE        (32),
    .TECHNOLOGY        ("GENERIC"),
    .REGISTERED_OUTPUT ("NO")
  ) u_ahb_sram (
    .HCLK      (HCLK),
    .HRESETn   (HRESETn),
    .HSEL      (1'b1),
    .HADDR     (vif.HADDR[15:0]),
    .HWDATA    (vif.HWDATA),
    .HRDATA    (dut_hrdata),
    .HWRITE    (vif.HWRITE),
    .HSIZE     (vif.HSIZE),
    .HBURST    (vif.HBURST),
    .HPROT     (vif.HPROT),
    .HTRANS    (vif.HTRANS),
    .HREADY    (vif.HREADY),
    .HREADYOUT (dut_hreadyout),
    .HRESP     (dut_hresp)
  );

  // RAM giu X cho toi khi duoc ghi; khoi tao bang 0 de doc byte chua
  // ghi bao gio van ra du lieu xac dinh (cac test random generic doc truoc
  // khi ghi). Scoreboard chi kiem tra cac byte ma test da ghi.
  initial for (int i = 0; i < $size(u_ahb_sram.ram_inst.mem); i++) u_ahb_sram.ram_inst.mem[i] = '0;

endmodule
