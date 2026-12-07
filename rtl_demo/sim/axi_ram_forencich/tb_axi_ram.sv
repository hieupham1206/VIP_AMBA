// Testbench cho axi_ram cua A. Forencich.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_ram_tests.sv"

module tb_axi_ram;
  // Cong ID cua DUT rong 4 bit, axi_if mang 8 bit (axi_agent_cfg.id_width = 4)
  wire [3:0] dut_bid, dut_rid;

  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  // Interface AXI4
  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Tao instance RAM AXI4 ma nguon mo cua Alex Forencich
  axi_ram #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(16),
    .STRB_WIDTH(4),
    .ID_WIDTH(4),
    .PIPELINE_OUTPUT(0)
  ) u_axi_ram (
    .clk            (aclk),
    .rst            (~aresetn),

    // Kenh dia chi ghi
    .s_axi_awid     (vif.awid[3:0]),
    .s_axi_awaddr   (vif.awaddr[15:0]),
    .s_axi_awlen    (vif.awlen),
    .s_axi_awsize   (vif.awsize),
    .s_axi_awburst  (vif.awburst),
    .s_axi_awlock   (vif.awlock),
    .s_axi_awcache  (vif.awcache),
    .s_axi_awprot   (vif.awprot),
    .s_axi_awvalid  (vif.awvalid),
    .s_axi_awready  (vif.awready),

    // Kenh du lieu ghi
    .s_axi_wdata    (vif.wdata),
    .s_axi_wstrb    (vif.wstrb),
    .s_axi_wlast    (vif.wlast),
    .s_axi_wvalid   (vif.wvalid),
    .s_axi_wready   (vif.wready),

    // Kenh response ghi
    .s_axi_bid      (dut_bid),
    .s_axi_bresp    (vif.bresp),
    .s_axi_bvalid   (vif.bvalid),
    .s_axi_bready   (vif.bready),

    // Kenh dia chi doc
    .s_axi_arid     (vif.arid[3:0]),
    .s_axi_araddr   (vif.araddr[15:0]),
    .s_axi_arlen    (vif.arlen),
    .s_axi_arsize   (vif.arsize),
    .s_axi_arburst  (vif.arburst),
    .s_axi_arlock   (vif.arlock),
    .s_axi_arcache  (vif.arcache),
    .s_axi_arprot   (vif.arprot),
    .s_axi_arvalid  (vif.arvalid),
    .s_axi_arready  (vif.arready),

    // Kenh du lieu doc
    .s_axi_rid      (dut_rid),
    .s_axi_rdata    (vif.rdata),
    .s_axi_rresp    (vif.rresp),
    .s_axi_rlast    (vif.rlast),
    .s_axi_rvalid   (vif.rvalid),
    .s_axi_rready   (vif.rready)
  );

  // Thiet lap UVM config DB va bat dau test

  assign vif.bid = {4'h0, dut_bid};
  assign vif.rid = {4'h0, dut_rid};

endmodule
