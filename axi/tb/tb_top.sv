`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_base_test.sv"
`include "axi_sanity_test.sv"
`include "axi_ooo_test.sv"
`include "axi_rtl_test.sv"
`include "axi_mixed_burst_test.sv"
`include "axi_err_inj_test.sv"
`include "axi_exclusive_test.sv"
`include "axi_lite_test.sv"
`include "axi_unaligned_narrow_test.sv"
`include "axi_buggy_ram_test.sv"
`include "axi_random_test.sv"
`include "axi_generic_tests.sv"

// Testbench rieng cho VIP AXI
//   Hai slave RTL dung chung input cua bus AXI; output cua chung qua mux:
//     mac dinh        : axi_ram       (bo nho AXI4 chuan, DUT tham chieu)
//     +AXI_DUT=BUGGY  : axi_ram_buggy (4 loi cai san)
module tb_top;

  logic aclk;
  logic aresetn;

  // Interface; axi_tb_harness tao clock va reset, dang ky interface
  // va goi UVM test
  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(20)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Chon DUT
  bit use_buggy = 0;
  initial begin
    string dut;
    if ($value$plusargs("AXI_DUT=%s", dut) && (dut == "BUGGY" || dut == "buggy"))
      use_buggy = 1;
    $display("[TB_TOP] AXI DUT = %s", use_buggy ? "axi_ram_buggy (injected bugs)" : "axi_ram (golden)");
  end

  // Output cua RAM chuan
  wire       g_awready, g_wready, g_bvalid, g_arready, g_rvalid, g_rlast;
  wire [3:0] g_bid, g_rid;
  wire [1:0] g_bresp, g_rresp;
  wire [31:0] g_rdata;

  // Output cua RAM co loi
  wire       b_awready, b_wready, b_bvalid, b_arready, b_rvalid, b_rlast;
  wire [3:0] b_bid, b_rid;
  wire [1:0] b_bresp, b_rresp;
  wire [31:0] b_rdata;

  axi_ram #(
    .DATA_WIDTH(32), .ADDR_WIDTH(32), .ID_WIDTH(4)
  ) u_ram (
    .clk(aclk), .rst_n(aresetn),
    .awid(vif.awid[3:0]), .awaddr(vif.awaddr), .awlen(vif.awlen), .awsize(vif.awsize),
    .awburst(vif.awburst), .awlock(vif.awlock), .awvalid(vif.awvalid), .awready(g_awready),
    .wdata(vif.wdata), .wstrb(vif.wstrb), .wlast(vif.wlast), .wvalid(vif.wvalid), .wready(g_wready),
    .bid(g_bid), .bresp(g_bresp), .bvalid(g_bvalid), .bready(vif.bready),
    .arid(vif.arid[3:0]), .araddr(vif.araddr), .arlen(vif.arlen), .arsize(vif.arsize),
    .arburst(vif.arburst), .arlock(vif.arlock), .arvalid(vif.arvalid), .arready(g_arready),
    .rid(g_rid), .rdata(g_rdata), .rresp(g_rresp), .rlast(g_rlast), .rvalid(g_rvalid), .rready(vif.rready)
  );

  axi_ram_buggy #(
    .DATA_WIDTH(32), .ADDR_WIDTH(32), .ID_WIDTH(4)
  ) u_ram_buggy (
    .clk(aclk), .rst_n(aresetn),
    .awid(vif.awid[3:0]), .awaddr(vif.awaddr), .awlen(vif.awlen), .awburst(vif.awburst),
    .awvalid(vif.awvalid), .awready(b_awready),
    .wdata(vif.wdata), .wstrb(vif.wstrb), .wlast(vif.wlast),
    .wvalid(vif.wvalid), .wready(b_wready),
    .bid(b_bid), .bresp(b_bresp), .bvalid(b_bvalid), .bready(vif.bready),
    .arid(vif.arid[3:0]), .araddr(vif.araddr), .arlen(vif.arlen), .arburst(vif.arburst),
    .arvalid(vif.arvalid), .arready(b_arready),
    .rid(b_rid), .rdata(b_rdata), .rresp(b_rresp), .rlast(b_rlast),
    .rvalid(b_rvalid), .rready(vif.rready)
  );

  // Mux tin hieu phia slave
  assign vif.awready = use_buggy ? b_awready : g_awready;
  assign vif.wready  = use_buggy ? b_wready  : g_wready;
  assign vif.bid     = use_buggy ? b_bid     : g_bid;
  assign vif.bresp   = use_buggy ? b_bresp   : g_bresp;
  assign vif.bvalid  = use_buggy ? b_bvalid  : g_bvalid;
  assign vif.buser   = '0;
  assign vif.arready = use_buggy ? b_arready : g_arready;
  assign vif.rid     = use_buggy ? b_rid     : g_rid;
  assign vif.rdata   = use_buggy ? b_rdata   : g_rdata;
  assign vif.rresp   = use_buggy ? b_rresp   : g_rresp;
  assign vif.rlast   = use_buggy ? b_rlast   : g_rlast;
  assign vif.rvalid  = use_buggy ? b_rvalid  : g_rvalid;
  assign vif.ruser   = '0;

  // Dump wave de debug: +DUMP
  initial
    if ($test$plusargs("DUMP")) begin
      $dumpfile("axi_vip.vcd");
      $dumpvars(0, tb_top);
    end

endmodule
