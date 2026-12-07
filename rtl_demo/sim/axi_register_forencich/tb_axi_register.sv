// Testbench cho axi_register cua A. Forencich.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_register_tests.sv"

module tb_axi_register;
  // Cong ID cua DUT rong 4 bit, axi_if mang 8 bit (axi_agent_cfg.id_width = 4)
  wire [3:0] dut_bid, dut_rid;
  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Tin hieu trung gian tu register slice toi RAM phia sau
  wire [3:0]   m_awid;
  wire [15:0]  m_awaddr;
  wire [7:0]   m_awlen;
  wire [2:0]   m_awsize;
  wire [1:0]   m_awburst;
  wire         m_awlock;
  wire [3:0]   m_awcache;
  wire [2:0]   m_awprot;
  wire [3:0]   m_awqos;
  wire [3:0]   m_awregion;
  wire         m_awvalid;
  wire         m_awready;

  wire [31:0]  m_wdata;
  wire [3:0]   m_wstrb;
  wire         m_wlast;
  wire         m_wvalid;
  wire         m_wready;

  wire [3:0]   m_bid;
  wire [1:0]   m_bresp;
  wire         m_bvalid;
  wire         m_bready;

  wire [3:0]   m_arid;
  wire [15:0]  m_araddr;
  wire [7:0]   m_arlen;
  wire [2:0]   m_arsize;
  wire [1:0]   m_arburst;
  wire         m_arlock;
  wire [3:0]   m_arcache;
  wire [2:0]   m_arprot;
  wire [3:0]   m_arqos;
  wire [3:0]   m_arregion;
  wire         m_arvalid;
  wire         m_arready;

  wire [3:0]   m_rid;
  wire [31:0]  m_rdata;
  wire [1:0]   m_rresp;
  wire         m_rlast;
  wire         m_rvalid;
  wire         m_rready;

  // DUT: register slice AXI4
  axi_register #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(16),
    .STRB_WIDTH(4),
    .ID_WIDTH(4),
    .AW_REG_TYPE(1),
    .W_REG_TYPE(2),
    .B_REG_TYPE(1),
    .AR_REG_TYPE(1),
    .R_REG_TYPE(2)
  ) u_axi_register (
    .clk            (aclk),
    .rst            (~aresetn),

    // Cong slave (tu VIP)
    .s_axi_awid     (vif.awid[3:0]),
    .s_axi_awaddr   (vif.awaddr[15:0]),
    .s_axi_awlen    (vif.awlen),
    .s_axi_awsize   (vif.awsize),
    .s_axi_awburst  (vif.awburst),
    .s_axi_awlock   (vif.awlock),
    .s_axi_awcache  (vif.awcache),
    .s_axi_awprot   (vif.awprot),
    .s_axi_awqos    (vif.awqos),
    .s_axi_awregion (4'b0),
    .s_axi_awuser   (1'b0),
    .s_axi_awvalid  (vif.awvalid),
    .s_axi_awready  (vif.awready),

    .s_axi_wdata    (vif.wdata),
    .s_axi_wstrb    (vif.wstrb),
    .s_axi_wlast    (vif.wlast),
    .s_axi_wuser    (1'b0),
    .s_axi_wvalid   (vif.wvalid),
    .s_axi_wready   (vif.wready),

    .s_axi_bid      (dut_bid),
    .s_axi_bresp    (vif.bresp),
    .s_axi_buser    (),
    .s_axi_bvalid   (vif.bvalid),
    .s_axi_bready   (vif.bready),

    .s_axi_arid     (vif.arid[3:0]),
    .s_axi_araddr   (vif.araddr[15:0]),
    .s_axi_arlen    (vif.arlen),
    .s_axi_arsize   (vif.arsize),
    .s_axi_arburst  (vif.arburst),
    .s_axi_arlock   (vif.arlock),
    .s_axi_arcache  (vif.arcache),
    .s_axi_arprot   (vif.arprot),
    .s_axi_arqos    (vif.arqos),
    .s_axi_arregion (4'b0),
    .s_axi_aruser   (1'b0),
    .s_axi_arvalid  (vif.arvalid),
    .s_axi_arready  (vif.arready),

    .s_axi_rid      (dut_rid),
    .s_axi_rdata    (vif.rdata),
    .s_axi_rresp    (vif.rresp),
    .s_axi_rlast    (vif.rlast),
    .s_axi_ruser    (),
    .s_axi_rvalid   (vif.rvalid),
    .s_axi_rready   (vif.rready),

    // Cong master (toi RAM phia sau)
    .m_axi_awid     (m_awid),
    .m_axi_awaddr   (m_awaddr),
    .m_axi_awlen    (m_awlen),
    .m_axi_awsize   (m_awsize),
    .m_axi_awburst  (m_awburst),
    .m_axi_awlock   (m_awlock),
    .m_axi_awcache  (m_awcache),
    .m_axi_awprot   (m_awprot),
    .m_axi_awqos    (m_awqos),
    .m_axi_awregion (m_awregion),
    .m_axi_awuser   (),
    .m_axi_awvalid  (m_awvalid),
    .m_axi_awready  (m_awready),

    .m_axi_wdata    (m_wdata),
    .m_axi_wstrb    (m_wstrb),
    .m_axi_wlast    (m_wlast),
    .m_axi_wuser    (),
    .m_axi_wvalid   (m_wvalid),
    .m_axi_wready   (m_wready),

    .m_axi_bid      (m_bid),
    .m_axi_bresp    (m_bresp),
    .m_axi_buser    (1'b0),
    .m_axi_bvalid   (m_bvalid),
    .m_axi_bready   (m_bready),

    .m_axi_arid     (m_arid),
    .m_axi_araddr   (m_araddr),
    .m_axi_arlen    (m_arlen),
    .m_axi_arsize   (m_arsize),
    .m_axi_arburst  (m_arburst),
    .m_axi_arlock   (m_arlock),
    .m_axi_arcache  (m_arcache),
    .m_axi_arprot   (m_arprot),
    .m_axi_arqos    (m_arqos),
    .m_axi_arregion (m_arregion),
    .m_axi_aruser   (),
    .m_axi_arvalid  (m_arvalid),
    .m_axi_arready  (m_arready),

    .m_axi_rid      (m_rid),
    .m_axi_rdata    (m_rdata),
    .m_axi_rresp    (m_rresp),
    .m_axi_rlast    (m_rlast),
    .m_axi_ruser    (1'b0),
    .m_axi_rvalid   (m_rvalid),
    .m_axi_rready   (m_rready)
  );

  // RAM AXI phia sau
  axi_ram #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(16),
    .STRB_WIDTH(4),
    .ID_WIDTH(4),
    .PIPELINE_OUTPUT(0)
  ) u_backend_ram (
    .clk            (aclk),
    .rst            (~aresetn),

    .s_axi_awid     (m_awid),
    .s_axi_awaddr   (m_awaddr),
    .s_axi_awlen    (m_awlen),
    .s_axi_awsize   (m_awsize),
    .s_axi_awburst  (m_awburst),
    .s_axi_awlock   (m_awlock),
    .s_axi_awcache  (m_awcache),
    .s_axi_awprot   (m_awprot),
    .s_axi_awvalid  (m_awvalid),
    .s_axi_awready  (m_awready),

    .s_axi_wdata    (m_wdata),
    .s_axi_wstrb    (m_wstrb),
    .s_axi_wlast    (m_wlast),
    .s_axi_wvalid   (m_wvalid),
    .s_axi_wready   (m_wready),

    .s_axi_bid      (m_bid),
    .s_axi_bresp    (m_bresp),
    .s_axi_bvalid   (m_bvalid),
    .s_axi_bready   (m_bready),

    .s_axi_arid     (m_arid),
    .s_axi_araddr   (m_araddr),
    .s_axi_arlen    (m_arlen),
    .s_axi_arsize   (m_arsize),
    .s_axi_arburst  (m_arburst),
    .s_axi_arlock   (m_arlock),
    .s_axi_arcache  (m_arcache),
    .s_axi_arprot   (m_arprot),
    .s_axi_arvalid  (m_arvalid),
    .s_axi_arready  (m_arready),

    .s_axi_rid      (m_rid),
    .s_axi_rdata    (m_rdata),
    .s_axi_rresp    (m_rresp),
    .s_axi_rlast    (m_rlast),
    .s_axi_rvalid   (m_rvalid),
    .s_axi_rready   (m_rready)
  );

  assign vif.bid = {4'h0, dut_bid};
  assign vif.rid = {4'h0, dut_rid};

endmodule
