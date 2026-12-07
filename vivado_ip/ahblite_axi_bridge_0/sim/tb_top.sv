// Testbench cho bridge AHB-Lite sang AXI4 cua Vivado.
`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import ahb_pkg::*;
import axi_pkg::*;
`include "ahb_tb_harness.sv"

module tb_top;
  logic clk, rst_n;

  ahb_if vif(clk, rst_n);                                    // Bus AHB (VIP master)
  ahb_tb_harness #(.RESET_NS(50)) harness (.hclk(clk), .hresetn(rst_n), .bus(vif));
  axi_if axi_vif(.aclk(clk), .aresetn(rst_n));               // Bus AXI (VIP slave)
  wire [3:0] awid, arid;

  ahblite_axi_bridge_0 u_dut (
    .s_ahb_hclk(clk), .s_ahb_hresetn(rst_n),
    .s_ahb_hsel(vif.HSEL), .s_ahb_haddr(vif.HADDR), .s_ahb_hprot(vif.HPROT), .s_ahb_htrans(vif.HTRANS),
    .s_ahb_hsize(vif.HSIZE), .s_ahb_hwrite(vif.HWRITE), .s_ahb_hburst(vif.HBURST), .s_ahb_hwdata(vif.HWDATA),
    .s_ahb_hready_out(vif.HREADYOUT), .s_ahb_hready_in(vif.HREADY), .s_ahb_hrdata(vif.HRDATA), .s_ahb_hresp(vif.HRESP),

    .m_axi_awid(awid), .m_axi_awlen(axi_vif.awlen), .m_axi_awsize(axi_vif.awsize), .m_axi_awburst(axi_vif.awburst),
    .m_axi_awcache(axi_vif.awcache), .m_axi_awaddr(axi_vif.awaddr), .m_axi_awprot(axi_vif.awprot),
    .m_axi_awvalid(axi_vif.awvalid), .m_axi_awready(axi_vif.awready), .m_axi_awlock(axi_vif.awlock),
    .m_axi_wdata(axi_vif.wdata), .m_axi_wstrb(axi_vif.wstrb), .m_axi_wlast(axi_vif.wlast),
    .m_axi_wvalid(axi_vif.wvalid), .m_axi_wready(axi_vif.wready),
    .m_axi_bid(axi_vif.bid[3:0]), .m_axi_bresp(axi_vif.bresp), .m_axi_bvalid(axi_vif.bvalid), .m_axi_bready(axi_vif.bready),
    .m_axi_arid(arid), .m_axi_arlen(axi_vif.arlen), .m_axi_arsize(axi_vif.arsize), .m_axi_arburst(axi_vif.arburst),
    .m_axi_arprot(axi_vif.arprot), .m_axi_arcache(axi_vif.arcache), .m_axi_arvalid(axi_vif.arvalid),
    .m_axi_araddr(axi_vif.araddr), .m_axi_arlock(axi_vif.arlock), .m_axi_arready(axi_vif.arready),
    .m_axi_rid(axi_vif.rid[3:0]), .m_axi_rdata(axi_vif.rdata), .m_axi_rresp(axi_vif.rresp),
    .m_axi_rvalid(axi_vif.rvalid), .m_axi_rlast(axi_vif.rlast), .m_axi_rready(axi_vif.rready)
  );

  // HSEL cua ahb_if la pull-up (tri1): muc 1 yeu vao cong VHDL thanh 'H',
  // bridge khong coi 'H' la '1', nen testbench phai lai no
  assign vif.HSEL = 1'b1;

  // cac tin hieu AXI ma bridge khong co
  assign axi_vif.awid = awid;
  assign axi_vif.arid = arid;
  assign axi_vif.awqos = 0;  assign axi_vif.arqos = 0;  assign axi_vif.awregion = 0;  assign axi_vif.arregion = 0;
  assign axi_vif.awuser = 0; assign axi_vif.wuser = 0;  assign axi_vif.aruser = 0;

  initial uvm_config_db#(virtual axi_if)::set(null, "*", "axi_vif", axi_vif);
endmodule

`include "ahb_base_test.sv"
`include "vivado_ip_tests.sv"
