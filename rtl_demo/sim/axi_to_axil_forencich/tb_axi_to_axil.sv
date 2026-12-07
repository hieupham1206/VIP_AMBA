// Testbench cho axi_axil_adapter cua A. Forencich (AXI4 sang AXI4-Lite).

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_to_axil_tests.sv"

module tb_axi_to_axil;
  // Cong ID cua DUT rong 4 bit, axi_if mang 8 bit (axi_agent_cfg.id_width = 4)
  wire [3:0] dut_bid, dut_rid;
  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Tin hieu AXI-Lite giua adapter va axil_ram
  wire [15:0]  m_axil_awaddr;
  wire [2:0]   m_axil_awprot;
  wire         m_axil_awvalid;
  wire         m_axil_awready;

  wire [31:0]  m_axil_wdata;
  wire [3:0]   m_axil_wstrb;
  wire         m_axil_wvalid;
  wire         m_axil_wready;

  wire [1:0]   m_axil_bresp;
  wire         m_axil_bvalid;
  wire         m_axil_bready;

  wire [15:0]  m_axil_araddr;
  wire [2:0]   m_axil_arprot;
  wire         m_axil_arvalid;
  wire         m_axil_arready;

  wire [31:0]  m_axil_rdata;
  wire [1:0]   m_axil_rresp;
  wire         m_axil_rvalid;
  wire         m_axil_rready;

  // DUT: adapter AXI sang AXI-Lite
  axi_axil_adapter #(
    .ADDR_WIDTH(16),
    .AXI_DATA_WIDTH(32),
    .AXI_STRB_WIDTH(4),
    .AXI_ID_WIDTH(4),
    .AXIL_DATA_WIDTH(32),
    .AXIL_STRB_WIDTH(4),
    .CONVERT_BURST(1),
    .CONVERT_NARROW_BURST(0)
  ) u_adapter (
    .clk              (aclk),
    .rst              (~aresetn),

    // Slave AXI4 (tu VIP)
    .s_axi_awid       (vif.awid[3:0]),
    .s_axi_awaddr     (vif.awaddr[15:0]),
    .s_axi_awlen      (vif.awlen),
    .s_axi_awsize     (vif.awsize),
    .s_axi_awburst    (vif.awburst),
    .s_axi_awlock     (vif.awlock),
    .s_axi_awcache    (vif.awcache),
    .s_axi_awprot     (vif.awprot),
    .s_axi_awvalid    (vif.awvalid),
    .s_axi_awready    (vif.awready),

    .s_axi_wdata      (vif.wdata),
    .s_axi_wstrb      (vif.wstrb),
    .s_axi_wlast      (vif.wlast),
    .s_axi_wvalid     (vif.wvalid),
    .s_axi_wready     (vif.wready),

    .s_axi_bid        (dut_bid),
    .s_axi_bresp      (vif.bresp),
    .s_axi_bvalid     (vif.bvalid),
    .s_axi_bready     (vif.bready),

    .s_axi_arid       (vif.arid[3:0]),
    .s_axi_araddr     (vif.araddr[15:0]),
    .s_axi_arlen      (vif.arlen),
    .s_axi_arsize     (vif.arsize),
    .s_axi_arburst    (vif.arburst),
    .s_axi_arlock     (vif.arlock),
    .s_axi_arcache    (vif.arcache),
    .s_axi_arprot     (vif.arprot),
    .s_axi_arvalid    (vif.arvalid),
    .s_axi_arready    (vif.arready),

    .s_axi_rid        (dut_rid),
    .s_axi_rdata      (vif.rdata),
    .s_axi_rresp      (vif.rresp),
    .s_axi_rlast      (vif.rlast),
    .s_axi_rvalid     (vif.rvalid),
    .s_axi_rready     (vif.rready),

    // Master AXI-Lite (toi axil_ram)
    .m_axil_awaddr    (m_axil_awaddr),
    .m_axil_awprot    (m_axil_awprot),
    .m_axil_awvalid   (m_axil_awvalid),
    .m_axil_awready   (m_axil_awready),

    .m_axil_wdata     (m_axil_wdata),
    .m_axil_wstrb     (m_axil_wstrb),
    .m_axil_wvalid    (m_axil_wvalid),
    .m_axil_wready    (m_axil_wready),

    .m_axil_bresp     (m_axil_bresp),
    .m_axil_bvalid    (m_axil_bvalid),
    .m_axil_bready    (m_axil_bready),

    .m_axil_araddr    (m_axil_araddr),
    .m_axil_arprot    (m_axil_arprot),
    .m_axil_arvalid   (m_axil_arvalid),
    .m_axil_arready   (m_axil_arready),

    .m_axil_rdata     (m_axil_rdata),
    .m_axil_rresp     (m_axil_rresp),
    .m_axil_rvalid    (m_axil_rvalid),
    .m_axil_rready    (m_axil_rready)
  );

  // RAM AXI-Lite phia sau
  axil_ram #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(16),
    .STRB_WIDTH(4),
    .PIPELINE_OUTPUT(0)
  ) u_backend_axil_ram (
    .clk              (aclk),
    .rst              (~aresetn),

    .s_axil_awaddr    (m_axil_awaddr),
    .s_axil_awprot    (m_axil_awprot),
    .s_axil_awvalid   (m_axil_awvalid),
    .s_axil_awready   (m_axil_awready),

    .s_axil_wdata     (m_axil_wdata),
    .s_axil_wstrb     (m_axil_wstrb),
    .s_axil_wvalid    (m_axil_wvalid),
    .s_axil_wready    (m_axil_wready),

    .s_axil_bresp     (m_axil_bresp),
    .s_axil_bvalid    (m_axil_bvalid),
    .s_axil_bready    (m_axil_bready),

    .s_axil_araddr    (m_axil_araddr),
    .s_axil_arprot    (m_axil_arprot),
    .s_axil_arvalid   (m_axil_arvalid),
    .s_axil_arready   (m_axil_arready),

    .s_axil_rdata     (m_axil_rdata),
    .s_axil_rresp     (m_axil_rresp),
    .s_axil_rvalid    (m_axil_rvalid),
    .s_axil_rready    (m_axil_rready)
  );

  assign vif.bid = {4'h0, dut_bid};
  assign vif.rid = {4'h0, dut_rid};

endmodule
