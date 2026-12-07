`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

import axi_pkg::*;
`include "axi_tb_harness.sv"
import ahb_pkg::*;

module tb_top;
  // Cong ID cua DUT rong 4 bit, axi_if mang 8 bit (axi_agent_cfg.id_width = 4)
  wire [3:0] dut_bid, dut_rid;
  logic clk;
  logic rst_n;

  // clock, reset (20 ns), config_db "vif", run_test va timeout: axi_tb_harness

  // Cac interface
  axi_if #(
    .AXI_ID_WIDTH(8),   // mac dinh cua interface (kieu virtual interface cua VIP); DUT dung 4 bit
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32),
    .AXI_PROT_WIDTH(3),
    .AXI_USER_WIDTH(1)
  ) axi_vif(.aclk(clk), .aresetn(rst_n));
  axi_tb_harness #(.RESET_NS(20)) harness (.aclk(clk), .aresetn(rst_n), .bus(axi_vif));

  ahb_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) ahb_vif(.HCLK(clk), .HRESETn(rst_n));

  // Tao instance DUT axi_ahblite_bridge_0 cua Vivado
  axi_ahblite_bridge_0 u_dut (
    .s_axi_aclk    (clk),
    .s_axi_aresetn (rst_n),
    
    .s_axi_awid    (axi_vif.awid[3:0]),
    .s_axi_awlen   (axi_vif.awlen),
    .s_axi_awsize  (axi_vif.awsize),
    .s_axi_awburst (axi_vif.awburst),
    .s_axi_awcache (axi_vif.awcache),
    .s_axi_awaddr  (axi_vif.awaddr),
    .s_axi_awprot  (axi_vif.awprot),
    .s_axi_awvalid (axi_vif.awvalid),
    .s_axi_awready (axi_vif.awready),
    .s_axi_awlock  (axi_vif.awlock),
    .s_axi_wdata   (axi_vif.wdata),
    .s_axi_wstrb   (axi_vif.wstrb),
    .s_axi_wlast   (axi_vif.wlast),
    .s_axi_wvalid  (axi_vif.wvalid),
    .s_axi_wready  (axi_vif.wready),
    .s_axi_bid     (dut_bid),
    .s_axi_bresp   (axi_vif.bresp),
    .s_axi_bvalid  (axi_vif.bvalid),
    .s_axi_bready  (axi_vif.bready),
    .s_axi_arid    (axi_vif.arid[3:0]),
    .s_axi_araddr  (axi_vif.araddr),
    .s_axi_arprot  (axi_vif.arprot),
    .s_axi_arcache (axi_vif.arcache),
    .s_axi_arvalid (axi_vif.arvalid),
    .s_axi_arlen   (axi_vif.arlen),
    .s_axi_arsize  (axi_vif.arsize),
    .s_axi_arburst (axi_vif.arburst),
    .s_axi_arlock  (axi_vif.arlock),
    .s_axi_arready (axi_vif.arready),
    .s_axi_rid     (dut_rid),
    .s_axi_rdata   (axi_vif.rdata),
    .s_axi_rresp   (axi_vif.rresp),
    .s_axi_rvalid  (axi_vif.rvalid),
    .s_axi_rlast   (axi_vif.rlast),
    .s_axi_rready  (axi_vif.rready),

    // Interface AHB master
    .m_ahb_haddr     (ahb_vif.HADDR),
    .m_ahb_hwrite    (ahb_vif.HWRITE),
    .m_ahb_hsize     (ahb_vif.HSIZE),
    .m_ahb_hburst    (ahb_vif.HBURST),
    .m_ahb_hprot     (ahb_vif.HPROT),
    .m_ahb_htrans    (ahb_vif.HTRANS),
    .m_ahb_hmastlock (ahb_vif.HMASTLOCK),
    .m_ahb_hwdata    (ahb_vif.HWDATA),
    .m_ahb_hready    (ahb_vif.HREADY),
    .m_ahb_hrdata    (ahb_vif.HRDATA),
    .m_ahb_hresp     (ahb_vif.HRESP)
  );

  // Noi co dinh cac tin hieu AXI ma IP Vivado de ho
  assign axi_vif.buser = 0;
  assign axi_vif.ruser = 0;

  // Bus AHB phia sau bridge (environment AHB cua test)
  initial uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_vif", ahb_vif);

  assign axi_vif.bid = {4'h0, dut_bid};
  assign axi_vif.rid = {4'h0, dut_rid};

endmodule

`include "vivado_axi_tests.sv"
`include "vivado_ip_tests.sv"
