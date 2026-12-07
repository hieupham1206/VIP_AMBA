// Testbench cho IP AXI4 cua Vivado co mot cong slave va mot cong master.
`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"
`include "vivado_axi_tests.sv"
`include "vivado_ip_tests.sv"

`ifndef AXI_IF_DATA_WIDTH
  `define AXI_IF_DATA_WIDTH 32
`endif
`ifndef XIL_M_WIDTH
  `define XIL_M_WIDTH `AXI_IF_DATA_WIDTH
`endif

module tb_top;
  localparam int MW = `XIL_M_WIDTH;
  logic clk, rst_n;

  axi_if vif  (.aclk(clk), .aresetn(rst_n));   // cong slave cua IP (VIP master)
  axi_if s_vif(.aclk(clk), .aresetn(rst_n));   // cong master cua IP (VIP slave)
  axi_tb_harness #(.RESET_NS(50)) harness (.aclk(clk), .aresetn(rst_n), .bus(vif));

  `XIL_DUT u_dut (
`ifdef XIL_SPLIT_CLK
    .s_axi_aclk(clk), .s_axi_aresetn(rst_n),
`else
    .aclk(clk), .aresetn(rst_n),
`endif
    .s_axi_awaddr(vif.awaddr), .s_axi_awlen(vif.awlen), .s_axi_awsize(vif.awsize), .s_axi_awburst(vif.awburst),
    .s_axi_awlock(vif.awlock), .s_axi_awcache(vif.awcache), .s_axi_awprot(vif.awprot),
`ifndef XIL_NO_REGION
    .s_axi_awregion(vif.awregion),
`endif
    .s_axi_awqos(vif.awqos), .s_axi_awvalid(vif.awvalid), .s_axi_awready(vif.awready),
    .s_axi_wdata(vif.wdata[MW-1:0]), .s_axi_wstrb(vif.wstrb[MW/8-1:0]), .s_axi_wlast(vif.wlast),
    .s_axi_wvalid(vif.wvalid), .s_axi_wready(vif.wready),
    .s_axi_bresp(vif.bresp), .s_axi_bvalid(vif.bvalid), .s_axi_bready(vif.bready),
    .s_axi_araddr(vif.araddr), .s_axi_arlen(vif.arlen), .s_axi_arsize(vif.arsize), .s_axi_arburst(vif.arburst),
    .s_axi_arlock(vif.arlock), .s_axi_arcache(vif.arcache), .s_axi_arprot(vif.arprot),
`ifndef XIL_NO_REGION
    .s_axi_arregion(vif.arregion),
`endif
    .s_axi_arqos(vif.arqos), .s_axi_arvalid(vif.arvalid), .s_axi_arready(vif.arready),
    .s_axi_rdata(vif.rdata[MW-1:0]), .s_axi_rresp(vif.rresp), .s_axi_rlast(vif.rlast),
    .s_axi_rvalid(vif.rvalid), .s_axi_rready(vif.rready),

    .m_axi_awaddr(s_vif.awaddr), .m_axi_awlen(s_vif.awlen), .m_axi_awsize(s_vif.awsize), .m_axi_awburst(s_vif.awburst),
    .m_axi_awlock(s_vif.awlock), .m_axi_awcache(s_vif.awcache), .m_axi_awprot(s_vif.awprot),
`ifndef XIL_NO_REGION
    .m_axi_awregion(s_vif.awregion),
`endif
    .m_axi_awqos(s_vif.awqos), .m_axi_awvalid(s_vif.awvalid), .m_axi_awready(s_vif.awready),
    .m_axi_wdata(s_vif.wdata), .m_axi_wstrb(s_vif.wstrb), .m_axi_wlast(s_vif.wlast),
    .m_axi_wvalid(s_vif.wvalid), .m_axi_wready(s_vif.wready),
    .m_axi_bresp(s_vif.bresp), .m_axi_bvalid(s_vif.bvalid), .m_axi_bready(s_vif.bready),
    .m_axi_araddr(s_vif.araddr), .m_axi_arlen(s_vif.arlen), .m_axi_arsize(s_vif.arsize), .m_axi_arburst(s_vif.arburst),
    .m_axi_arlock(s_vif.arlock), .m_axi_arcache(s_vif.arcache), .m_axi_arprot(s_vif.arprot),
`ifndef XIL_NO_REGION
    .m_axi_arregion(s_vif.arregion),
`endif
    .m_axi_arqos(s_vif.arqos), .m_axi_arvalid(s_vif.arvalid), .m_axi_arready(s_vif.arready),
    .m_axi_rdata(s_vif.rdata), .m_axi_rresp(s_vif.rresp), .m_axi_rlast(s_vif.rlast),
    .m_axi_rvalid(s_vif.rvalid), .m_axi_rready(s_vif.rready)
  );

  // IP khong co tin hieu ID / USER: ID bang 0 tren ca hai bus (viv_no_id)
  assign vif.bid = 0;    assign vif.rid = 0;    assign vif.buser = 0;  assign vif.ruser = 0;
  assign s_vif.awid = 0; assign s_vif.arid = 0;
  assign s_vif.awuser = 0; assign s_vif.wuser = 0; assign s_vif.aruser = 0;
`ifdef XIL_NO_REGION
  assign s_vif.awregion = 0; assign s_vif.arregion = 0;
`endif
  if (MW < `AXI_IF_DATA_WIDTH) begin : g_narrow   // cac lane cao khong dung cua cong slave hep
    assign vif.rdata[`AXI_IF_DATA_WIDTH-1:MW] = '0;
  end

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_slave_if_0", s_vif);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_no_id", 1);
    uvm_config_db#(int unsigned)::set(null, "*", "viv_scb", 1);
    if (MW < `AXI_IF_DATA_WIDTH) begin
      uvm_config_db#(int unsigned)::set(null, "*", "viv_m_width", MW);
      uvm_config_db#(int unsigned)::set(null, "*", "viv_s_width", `AXI_IF_DATA_WIDTH);
    end
  end
endmodule
