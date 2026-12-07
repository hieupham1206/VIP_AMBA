// SoC dung tu cac IP Xilinx Vivado (test: amba_xil_soc_tests.sv).

`ifndef AMBA_XIL_SOC_TB_SV
`define AMBA_XIL_SOC_TB_SV

`include "axi_tb_harness.sv"

module amba_xil_soc_tb;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import amba_pkg::*;

  `include "../tests/amba_xil_soc_tests.sv"

  logic clk, rst_n;

  axi_if cpu0    (clk, rst_n);
  axi_if axi_rs  (clk, rst_n);
  axi_if axi_m00 (clk, rst_n);
  axi_if axi_m01 (clk, rst_n);
  axi_if axi_mem (clk, rst_n);
  ahb_if ahb_mem (clk, rst_n);
  ahb_if dma     (clk, rst_n);
  axi_if dma_axi (clk, rst_n);
  axi_if apb_axi (clk, rst_n);
  apb_if apb_s0  (clk, rst_n);

  axi_tb_harness #(.RESET_NS(40)) harness (.aclk(clk), .aresetn(rst_n), .bus(cpu0));

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "cpu0_vif",    cpu0);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_rs_vif",  axi_rs);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_m00_vif", axi_m00);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_m01_vif", axi_m01);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_mem_vif", axi_mem);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_mem_vif", ahb_mem);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "dma_vif",     dma);
    uvm_config_db#(virtual axi_if)::set(null, "*", "dma_axi_vif", dma_axi);
    uvm_config_db#(virtual axi_if)::set(null, "*", "apb_axi_vif", apb_axi);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_s0_vif",  apb_s0);
    // PENABLE cua bridge APB dung chung cho 4 tin hieu chon slave
    apb_s0.sva_penable_needs_psel = 1'b0;
  end

  // Noi cong AXI4 cua IP khong co tin hieu ID / USER
  `define XIL_AXI_S(P, B) \
    .``P``_awaddr(B.awaddr), .``P``_awlen(B.awlen), .``P``_awsize(B.awsize), .``P``_awburst(B.awburst), \
    .``P``_awlock(B.awlock), .``P``_awcache(B.awcache), .``P``_awprot(B.awprot), .``P``_awqos(B.awqos), \
    .``P``_awvalid(B.awvalid), .``P``_awready(B.awready), \
    .``P``_wdata(B.wdata), .``P``_wstrb(B.wstrb), .``P``_wlast(B.wlast), .``P``_wvalid(B.wvalid), .``P``_wready(B.wready), \
    .``P``_bresp(B.bresp), .``P``_bvalid(B.bvalid), .``P``_bready(B.bready), \
    .``P``_araddr(B.araddr), .``P``_arlen(B.arlen), .``P``_arsize(B.arsize), .``P``_arburst(B.arburst), \
    .``P``_arlock(B.arlock), .``P``_arcache(B.arcache), .``P``_arprot(B.arprot), .``P``_arqos(B.arqos), \
    .``P``_arvalid(B.arvalid), .``P``_arready(B.arready), \
    .``P``_rdata(B.rdata), .``P``_rresp(B.rresp), .``P``_rlast(B.rlast), .``P``_rvalid(B.rvalid), .``P``_rready(B.rready)

  // cpu0 -> register slice -> axi_rs
  axi_register_slice_0 u_rs (.aclk(clk), .aresetn(rst_n),
    `XIL_AXI_S(s_axi, cpu0), .s_axi_awregion(cpu0.awregion), .s_axi_arregion(cpu0.arregion),
    `XIL_AXI_S(m_axi, axi_rs), .m_axi_awregion(axi_rs.awregion), .m_axi_arregion(axi_rs.arregion));

  // axi_rs -> crossbar 1x2 -> axi_m00 / axi_m01
  axi_crossbar_0 u_xbar (.aclk(clk), .aresetn(rst_n),
    `XIL_AXI_S(s_axi, axi_rs),
    .m_axi_awaddr ({axi_m01.awaddr,  axi_m00.awaddr}),  .m_axi_awlen  ({axi_m01.awlen,  axi_m00.awlen}),
    .m_axi_awsize ({axi_m01.awsize,  axi_m00.awsize}),  .m_axi_awburst({axi_m01.awburst, axi_m00.awburst}),
    .m_axi_awlock ({axi_m01.awlock,  axi_m00.awlock}),  .m_axi_awcache({axi_m01.awcache, axi_m00.awcache}),
    .m_axi_awprot ({axi_m01.awprot,  axi_m00.awprot}),  .m_axi_awregion({axi_m01.awregion, axi_m00.awregion}),
    .m_axi_awqos  ({axi_m01.awqos,   axi_m00.awqos}),   .m_axi_awvalid({axi_m01.awvalid, axi_m00.awvalid}),
    .m_axi_awready({axi_m01.awready, axi_m00.awready}),
    .m_axi_wdata  ({axi_m01.wdata,   axi_m00.wdata}),   .m_axi_wstrb  ({axi_m01.wstrb,  axi_m00.wstrb}),
    .m_axi_wlast  ({axi_m01.wlast,   axi_m00.wlast}),   .m_axi_wvalid ({axi_m01.wvalid, axi_m00.wvalid}),
    .m_axi_wready ({axi_m01.wready,  axi_m00.wready}),
    .m_axi_bresp  ({axi_m01.bresp,   axi_m00.bresp}),   .m_axi_bvalid ({axi_m01.bvalid, axi_m00.bvalid}),
    .m_axi_bready ({axi_m01.bready,  axi_m00.bready}),
    .m_axi_araddr ({axi_m01.araddr,  axi_m00.araddr}),  .m_axi_arlen  ({axi_m01.arlen,  axi_m00.arlen}),
    .m_axi_arsize ({axi_m01.arsize,  axi_m00.arsize}),  .m_axi_arburst({axi_m01.arburst, axi_m00.arburst}),
    .m_axi_arlock ({axi_m01.arlock,  axi_m00.arlock}),  .m_axi_arcache({axi_m01.arcache, axi_m00.arcache}),
    .m_axi_arprot ({axi_m01.arprot,  axi_m00.arprot}),  .m_axi_arregion({axi_m01.arregion, axi_m00.arregion}),
    .m_axi_arqos  ({axi_m01.arqos,   axi_m00.arqos}),   .m_axi_arvalid({axi_m01.arvalid, axi_m00.arvalid}),
    .m_axi_arready({axi_m01.arready, axi_m00.arready}),
    .m_axi_rdata  ({axi_m01.rdata,   axi_m00.rdata}),   .m_axi_rresp  ({axi_m01.rresp,  axi_m00.rresp}),
    .m_axi_rlast  ({axi_m01.rlast,   axi_m00.rlast}),   .m_axi_rvalid ({axi_m01.rvalid, axi_m00.rvalid}),
    .m_axi_rready ({axi_m01.rready,  axi_m00.rready}));

  // axi_m00 -> data FIFO -> axi_mem
  axi_data_fifo_0 u_fifo (.aclk(clk), .aresetn(rst_n),
    `XIL_AXI_S(s_axi, axi_m00), .s_axi_awregion(axi_m00.awregion), .s_axi_arregion(axi_m00.arregion),
    `XIL_AXI_S(m_axi, axi_mem), .m_axi_awregion(axi_mem.awregion), .m_axi_arregion(axi_mem.arregion));

  // axi_m01 -> bridge AXI4 sang AHB-Lite -> ahb_mem
  axi_ahblite_bridge_0 u_axi2ahb (.s_axi_aclk(clk), .s_axi_aresetn(rst_n),
    .s_axi_awid(4'h0), .s_axi_awlen(axi_m01.awlen), .s_axi_awsize(axi_m01.awsize), .s_axi_awburst(axi_m01.awburst),
    .s_axi_awcache(axi_m01.awcache), .s_axi_awaddr(axi_m01.awaddr), .s_axi_awprot(axi_m01.awprot),
    .s_axi_awvalid(axi_m01.awvalid), .s_axi_awready(axi_m01.awready), .s_axi_awlock(axi_m01.awlock),
    .s_axi_wdata(axi_m01.wdata), .s_axi_wstrb(axi_m01.wstrb), .s_axi_wlast(axi_m01.wlast),
    .s_axi_wvalid(axi_m01.wvalid), .s_axi_wready(axi_m01.wready),
    .s_axi_bid(), .s_axi_bresp(axi_m01.bresp), .s_axi_bvalid(axi_m01.bvalid), .s_axi_bready(axi_m01.bready),
    .s_axi_arid(4'h0), .s_axi_araddr(axi_m01.araddr), .s_axi_arprot(axi_m01.arprot), .s_axi_arcache(axi_m01.arcache),
    .s_axi_arvalid(axi_m01.arvalid), .s_axi_arlen(axi_m01.arlen), .s_axi_arsize(axi_m01.arsize),
    .s_axi_arburst(axi_m01.arburst), .s_axi_arlock(axi_m01.arlock), .s_axi_arready(axi_m01.arready),
    .s_axi_rid(), .s_axi_rdata(axi_m01.rdata), .s_axi_rresp(axi_m01.rresp), .s_axi_rvalid(axi_m01.rvalid),
    .s_axi_rlast(axi_m01.rlast), .s_axi_rready(axi_m01.rready),
    .m_ahb_haddr(ahb_mem.HADDR), .m_ahb_hwrite(ahb_mem.HWRITE), .m_ahb_hsize(ahb_mem.HSIZE),
    .m_ahb_hburst(ahb_mem.HBURST), .m_ahb_hprot(ahb_mem.HPROT), .m_ahb_htrans(ahb_mem.HTRANS),
    .m_ahb_hmastlock(ahb_mem.HMASTLOCK), .m_ahb_hwdata(ahb_mem.HWDATA), .m_ahb_hready(ahb_mem.HREADY),
    .m_ahb_hrdata(ahb_mem.HRDATA), .m_ahb_hresp(ahb_mem.HRESP));

  // dma -> bridge AHB-Lite sang AXI4 -> dma_axi
  wire [3:0] dma_awid, dma_arid;
  assign dma.HSEL = 1'b1;   // phai lai: pull-up cua ahb_if vao cong VHDL thanh 'H'
  ahblite_axi_bridge_0 u_ahb2axi (.s_ahb_hclk(clk), .s_ahb_hresetn(rst_n),
    .s_ahb_hsel(dma.HSEL), .s_ahb_haddr(dma.HADDR), .s_ahb_hprot(dma.HPROT), .s_ahb_htrans(dma.HTRANS),
    .s_ahb_hsize(dma.HSIZE), .s_ahb_hwrite(dma.HWRITE), .s_ahb_hburst(dma.HBURST), .s_ahb_hwdata(dma.HWDATA),
    .s_ahb_hready_out(dma.HREADYOUT), .s_ahb_hready_in(dma.HREADY), .s_ahb_hrdata(dma.HRDATA), .s_ahb_hresp(dma.HRESP),
    .m_axi_awid(dma_awid), .m_axi_awlen(dma_axi.awlen), .m_axi_awsize(dma_axi.awsize), .m_axi_awburst(dma_axi.awburst),
    .m_axi_awcache(dma_axi.awcache), .m_axi_awaddr(dma_axi.awaddr), .m_axi_awprot(dma_axi.awprot),
    .m_axi_awvalid(dma_axi.awvalid), .m_axi_awready(dma_axi.awready), .m_axi_awlock(dma_axi.awlock),
    .m_axi_wdata(dma_axi.wdata), .m_axi_wstrb(dma_axi.wstrb), .m_axi_wlast(dma_axi.wlast),
    .m_axi_wvalid(dma_axi.wvalid), .m_axi_wready(dma_axi.wready),
    .m_axi_bid(dma_awid), .m_axi_bresp(dma_axi.bresp), .m_axi_bvalid(dma_axi.bvalid), .m_axi_bready(dma_axi.bready),
    .m_axi_arid(dma_arid), .m_axi_arlen(dma_axi.arlen), .m_axi_arsize(dma_axi.arsize), .m_axi_arburst(dma_axi.arburst),
    .m_axi_arprot(dma_axi.arprot), .m_axi_arcache(dma_axi.arcache), .m_axi_arvalid(dma_axi.arvalid),
    .m_axi_araddr(dma_axi.araddr), .m_axi_arlock(dma_axi.arlock), .m_axi_arready(dma_axi.arready),
    .m_axi_rid(dma_arid), .m_axi_rdata(dma_axi.rdata), .m_axi_rresp(dma_axi.rresp),
    .m_axi_rvalid(dma_axi.rvalid), .m_axi_rlast(dma_axi.rlast), .m_axi_rready(dma_axi.rready));
  // MMU khong co tin hieu ID: response mang ID cua bridge
  // (tren duong nay moi luc chi co mot transaction outstanding)
  assign dma_axi.awid = dma_awid;  assign dma_axi.arid = dma_arid;
  assign dma_axi.bid  = dma_awid;  assign dma_axi.rid  = dma_arid;

  // dma_axi -> MMU -> apb_axi
  axi_mmu_0 u_mmu (.aclk(clk), .aresetn(rst_n),
    `XIL_AXI_S(s_axi, dma_axi), `XIL_AXI_S(m_axi, apb_axi));

  // apb_axi -> bridge AXI4-Lite sang APB3 -> apb_s0 (APB slave 1 cua bridge)
  wire [3:0] psel;
  axi_apb_bridge_0 u_axi2apb (.s_axi_aclk(clk), .s_axi_aresetn(rst_n),
    .s_axi_awaddr(apb_axi.awaddr), .s_axi_awvalid(apb_axi.awvalid), .s_axi_awready(apb_axi.awready),
    .s_axi_wdata(apb_axi.wdata), .s_axi_wvalid(apb_axi.wvalid), .s_axi_wready(apb_axi.wready),
    .s_axi_bresp(apb_axi.bresp), .s_axi_bvalid(apb_axi.bvalid), .s_axi_bready(apb_axi.bready),
    .s_axi_araddr(apb_axi.araddr), .s_axi_arvalid(apb_axi.arvalid), .s_axi_arready(apb_axi.arready),
    .s_axi_rdata(apb_axi.rdata), .s_axi_rresp(apb_axi.rresp), .s_axi_rvalid(apb_axi.rvalid), .s_axi_rready(apb_axi.rready),
    .m_apb_paddr(apb_s0.PADDR), .m_apb_psel(psel), .m_apb_penable(apb_s0.PENABLE), .m_apb_pwrite(apb_s0.PWRITE),
    .m_apb_pwdata(apb_s0.PWDATA), .m_apb_pready({3'b000, apb_s0.PREADY}), .m_apb_prdata(apb_s0.PRDATA),
    .m_apb_prdata2(32'h0), .m_apb_prdata3(32'h0), .m_apb_prdata4(32'h0), .m_apb_pslverr({3'b000, apb_s0.PSLVERR}));
  assign apb_s0.PSEL  = psel[0];
  assign apb_axi.rlast = 1'b1;   // Slave AXI4-Lite: beat doc nao cung la beat cuoi

  // cac tin hieu khong IP nao lai tren bus (khong co ID / USER / REGION)
  assign cpu0.bid = 0;     assign cpu0.rid = 0;     assign cpu0.buser = 0;    assign cpu0.ruser = 0;
  assign axi_rs.awid = 0;  assign axi_rs.arid = 0;  assign axi_rs.bid = 0;    assign axi_rs.rid = 0;
  assign axi_m00.awid = 0; assign axi_m00.arid = 0; assign axi_m00.bid = 0;   assign axi_m00.rid = 0;
  assign axi_m01.awid = 0; assign axi_m01.arid = 0; assign axi_m01.bid = 0;   assign axi_m01.rid = 0;
  assign axi_mem.awid = 0; assign axi_mem.arid = 0;
  assign apb_axi.awid = 0; assign apb_axi.arid = 0; assign apb_axi.bid = 0;   assign apb_axi.rid = 0;
  assign dma_axi.awqos = 0; assign dma_axi.arqos = 0; assign dma_axi.awregion = 0; assign dma_axi.arregion = 0;
  assign apb_axi.awregion = 0; assign apb_axi.arregion = 0;
  assign axi_rs.awuser = 0;  assign axi_rs.wuser = 0;  assign axi_rs.aruser = 0;  assign axi_rs.buser = 0;  assign axi_rs.ruser = 0;
  assign axi_m00.awuser = 0; assign axi_m00.wuser = 0; assign axi_m00.aruser = 0; assign axi_m00.buser = 0; assign axi_m00.ruser = 0;
  assign axi_m01.awuser = 0; assign axi_m01.wuser = 0; assign axi_m01.aruser = 0; assign axi_m01.buser = 0; assign axi_m01.ruser = 0;
  assign axi_mem.awuser = 0; assign axi_mem.wuser = 0; assign axi_mem.aruser = 0;
  assign dma_axi.awuser = 0; assign dma_axi.wuser = 0; assign dma_axi.aruser = 0; assign dma_axi.buser = 0; assign dma_axi.ruser = 0;
  assign apb_axi.awuser = 0; assign apb_axi.wuser = 0; assign apb_axi.aruser = 0; assign apb_axi.buser = 0; assign apb_axi.ruser = 0;
  `undef XIL_AXI_S
endmodule

`endif
