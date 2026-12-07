`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

import axi_pkg::*;
`include "axi_tb_harness.sv"

module tb_top;
  logic clk;
  logic rst_n;

  // clock, reset (20 ns), config_db "vif", run_test va timeout: axi_tb_harness

  // Cac interface
  // Master lai vao S00_AXI
  axi_if #(
    .AXI_ID_WIDTH(8),   // mac dinh cua interface (kieu virtual interface cua VIP); DUT dung 4 bit
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32),
    .AXI_PROT_WIDTH(3),
    .AXI_USER_WIDTH(1)
  ) axi_s00_vif(.aclk(clk), .aresetn(rst_n));
  axi_tb_harness #(.RESET_NS(20)) harness (.aclk(clk), .aresetn(rst_n), .bus(axi_s00_vif));

  // Slave nhan tu M00_AXI
  axi_if #(
    .AXI_ID_WIDTH(8),   // mac dinh cua interface (kieu virtual interface cua VIP); DUT dung 4 bit
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32),
    .AXI_PROT_WIDTH(3),
    .AXI_USER_WIDTH(1)
  ) axi_m00_vif(.aclk(clk), .aresetn(rst_n));

  // Slave nhan tu M01_AXI
  axi_if #(
    .AXI_ID_WIDTH(8),   // mac dinh cua interface (kieu virtual interface cua VIP); DUT dung 4 bit
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32),
    .AXI_PROT_WIDTH(3),
    .AXI_USER_WIDTH(1)
  ) axi_m01_vif(.aclk(clk), .aresetn(rst_n));

  // Tao instance DUT axi_crossbar_0 cua Vivado
  axi_crossbar_0 u_dut (
    .aclk    (clk),
    .aresetn (rst_n),
    
    // S00_AXI
    .s_axi_awaddr  (axi_s00_vif.awaddr),
    .s_axi_awlen   (axi_s00_vif.awlen),
    .s_axi_awsize  (axi_s00_vif.awsize),
    .s_axi_awburst (axi_s00_vif.awburst),
    .s_axi_awlock  (axi_s00_vif.awlock),
    .s_axi_awcache (axi_s00_vif.awcache),
    .s_axi_awprot  (axi_s00_vif.awprot),
    .s_axi_awqos   (axi_s00_vif.awqos),
    .s_axi_awvalid (axi_s00_vif.awvalid),
    .s_axi_awready (axi_s00_vif.awready),
    .s_axi_wdata   (axi_s00_vif.wdata),
    .s_axi_wstrb   (axi_s00_vif.wstrb),
    .s_axi_wlast   (axi_s00_vif.wlast),
    .s_axi_wvalid  (axi_s00_vif.wvalid),
    .s_axi_wready  (axi_s00_vif.wready),
    .s_axi_bresp   (axi_s00_vif.bresp),
    .s_axi_bvalid  (axi_s00_vif.bvalid),
    .s_axi_bready  (axi_s00_vif.bready),
    .s_axi_araddr  (axi_s00_vif.araddr),
    .s_axi_arlen   (axi_s00_vif.arlen),
    .s_axi_arsize  (axi_s00_vif.arsize),
    .s_axi_arburst (axi_s00_vif.arburst),
    .s_axi_arlock  (axi_s00_vif.arlock),
    .s_axi_arcache (axi_s00_vif.arcache),
    .s_axi_arprot  (axi_s00_vif.arprot),
    .s_axi_arqos   (axi_s00_vif.arqos),
    .s_axi_arvalid (axi_s00_vif.arvalid),
    .s_axi_arready (axi_s00_vif.arready),
    .s_axi_rdata   (axi_s00_vif.rdata),
    .s_axi_rresp   (axi_s00_vif.rresp),
    .s_axi_rlast   (axi_s00_vif.rlast),
    .s_axi_rvalid  (axi_s00_vif.rvalid),
    .s_axi_rready  (axi_s00_vif.rready),
    
    // M00_AXI va M01_AXI ghep noi tiep
    .m_axi_awaddr  ({axi_m01_vif.awaddr,  axi_m00_vif.awaddr}),
    .m_axi_awlen   ({axi_m01_vif.awlen,   axi_m00_vif.awlen}),
    .m_axi_awsize  ({axi_m01_vif.awsize,  axi_m00_vif.awsize}),
    .m_axi_awburst ({axi_m01_vif.awburst, axi_m00_vif.awburst}),
    .m_axi_awlock  ({axi_m01_vif.awlock, axi_m00_vif.awlock}),
    .m_axi_awcache ({axi_m01_vif.awcache, axi_m00_vif.awcache}),
    .m_axi_awprot  ({axi_m01_vif.awprot,  axi_m00_vif.awprot}),
    .m_axi_awregion({axi_m01_vif.awregion,axi_m00_vif.awregion}),
    .m_axi_awqos   ({axi_m01_vif.awqos,   axi_m00_vif.awqos}),
    .m_axi_awvalid ({axi_m01_vif.awvalid, axi_m00_vif.awvalid}),
    .m_axi_awready ({axi_m01_vif.awready, axi_m00_vif.awready}),
    .m_axi_wdata   ({axi_m01_vif.wdata,   axi_m00_vif.wdata}),
    .m_axi_wstrb   ({axi_m01_vif.wstrb,   axi_m00_vif.wstrb}),
    .m_axi_wlast   ({axi_m01_vif.wlast,   axi_m00_vif.wlast}),
    .m_axi_wvalid  ({axi_m01_vif.wvalid,  axi_m00_vif.wvalid}),
    .m_axi_wready  ({axi_m01_vif.wready,  axi_m00_vif.wready}),
    .m_axi_bresp   ({axi_m01_vif.bresp,   axi_m00_vif.bresp}),
    .m_axi_bvalid  ({axi_m01_vif.bvalid,  axi_m00_vif.bvalid}),
    .m_axi_bready  ({axi_m01_vif.bready,  axi_m00_vif.bready}),
    .m_axi_araddr  ({axi_m01_vif.araddr,  axi_m00_vif.araddr}),
    .m_axi_arlen   ({axi_m01_vif.arlen,   axi_m00_vif.arlen}),
    .m_axi_arsize  ({axi_m01_vif.arsize,  axi_m00_vif.arsize}),
    .m_axi_arburst ({axi_m01_vif.arburst, axi_m00_vif.arburst}),
    .m_axi_arlock  ({axi_m01_vif.arlock, axi_m00_vif.arlock}),
    .m_axi_arcache ({axi_m01_vif.arcache, axi_m00_vif.arcache}),
    .m_axi_arprot  ({axi_m01_vif.arprot,  axi_m00_vif.arprot}),
    .m_axi_arregion({axi_m01_vif.arregion,axi_m00_vif.arregion}),
    .m_axi_arqos   ({axi_m01_vif.arqos,   axi_m00_vif.arqos}),
    .m_axi_arvalid ({axi_m01_vif.arvalid, axi_m00_vif.arvalid}),
    .m_axi_arready ({axi_m01_vif.arready, axi_m00_vif.arready}),
    .m_axi_rdata   ({axi_m01_vif.rdata,   axi_m00_vif.rdata}),
    .m_axi_rresp   ({axi_m01_vif.rresp,   axi_m00_vif.rresp}),
    .m_axi_rlast   ({axi_m01_vif.rlast,   axi_m00_vif.rlast}),
    .m_axi_rvalid  ({axi_m01_vif.rvalid,  axi_m00_vif.rvalid}),
    .m_axi_rready  ({axi_m01_vif.rready,  axi_m00_vif.rready})
  );

  // Noi co dinh cac tin hieu AXI ma IP Vivado de ho (output phia master)
  assign axi_s00_vif.bid = 0;
  assign axi_s00_vif.buser = 0;
  assign axi_s00_vif.rid = 0;
  assign axi_s00_vif.ruser = 0;
  
  assign axi_m00_vif.awid = 0;
  assign axi_m00_vif.awuser = 0;
  assign axi_m00_vif.wuser = 0;
  assign axi_m00_vif.arid = 0;
  assign axi_m00_vif.aruser = 0;

  assign axi_m01_vif.awid = 0;
  assign axi_m01_vif.awuser = 0;
  assign axi_m01_vif.wuser = 0;
  assign axi_m01_vif.arid = 0;
  assign axi_m01_vif.aruser = 0;

  // cac cong master cua crossbar: VIP slave 0 va 1 tra loi o do (ACTIVE)
  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_slave_if_0", axi_m00_vif);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_slave_if_1", axi_m01_vif);
    // hai cua so 4KB (C_M_AXI_BASE_ADDR / C_M_AXI_ADDR_WIDTH = 12); khong co tin hieu ID
    uvm_config_db#(int unsigned)::set(null, "*", "viv_n_slaves", 2);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_base_0", 32'h0000_0000);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_base_1", 32'h0010_0000);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_no_id", 1);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_scb", 1);
  end

endmodule

`include "vivado_axi_tests.sv"
`include "vivado_ip_tests.sv"
