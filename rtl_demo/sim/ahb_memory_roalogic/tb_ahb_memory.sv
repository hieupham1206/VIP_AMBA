// Testbench cho ahb3lite_sram1rw cua Roa Logic (cau hinh bo nho).

`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import ahb_pkg::*;
`include "ahb_tb_harness.sv"
import ahb3lite_pkg::*;

`include "ahb_memory_tests.sv"

module tb_ahb_memory;
  bit clk;
  bit resetn;

  // clock, reset (30 ns), config_db va run_test: ahb_tb_harness
  ahb_if ahb_vif(clk, resetn);
  ahb_tb_harness #(.RESET_NS(30)) harness (.hclk(clk), .hresetn(resetn), .bus(ahb_vif));

  wire [31:0] dut_hrdata;
  wire        dut_hreadyout;
  wire        dut_hresp;

  assign ahb_vif.HRDATA = dut_hrdata;
  assign ahb_vif.HREADY = dut_hreadyout;
  assign ahb_vif.HRESP  = dut_hresp;

  ahb3lite_sram1rw #(
    .HADDR_SIZE(16), .HDATA_SIZE(32)
  ) u_mem (
    .HRESETn   (resetn),
    .HCLK      (clk),
    .HSEL      (1'b1),
    .HADDR     (ahb_vif.HADDR[15:0]),
    .HWDATA    (ahb_vif.HWDATA),
    .HRDATA    (dut_hrdata),
    .HWRITE    (ahb_vif.HWRITE),
    .HSIZE     (ahb_vif.HSIZE),
    .HBURST    (ahb_vif.HBURST),
    .HPROT     (ahb_vif.HPROT),
    .HTRANS    (ahb_vif.HTRANS),
    .HREADYOUT (dut_hreadyout),
    .HREADY    (ahb_vif.HREADY),
    .HRESP     (dut_hresp)
  );

  // RAM giu X cho toi khi duoc ghi; khoi tao bang 0 de doc byte chua
  // ghi bao gio van ra du lieu xac dinh (cac test random generic doc truoc
  // khi ghi). Scoreboard chi kiem tra cac byte ma test da ghi.
  initial for (int i = 0; i < $size(u_mem.ram_inst.mem); i++) u_mem.ram_inst.mem[i] = '0;

endmodule
