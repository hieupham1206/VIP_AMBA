// Testbench cho AXI crossbar 2x2 cua A. Forencich: hai VIP master AXI, hai RAM AXI.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_crossbar_tests.sv"

module tb_axi_crossbar;

  localparam S_COUNT    = 2;
  localparam M_COUNT    = 2;
  localparam DATA_WIDTH = 32;
  localparam ADDR_WIDTH = 32;
  localparam STRB_WIDTH = 4;
  localparam S_ID_WIDTH = 4;
  localparam M_ID_WIDTH = 5; // S_ID_WIDTH + $clog2(S_COUNT) = 4 + 1 = 5

  logic clk;
  logic rst_n;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  // 2 interface cho VIP master
  axi_if m_vif0(clk, rst_n);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(clk), .aresetn(rst_n), .bus(m_vif0));
  axi_if m_vif1(clk, rst_n);

  // Day cho cac cong master cua crossbar (toi RAM 0 va RAM 1)
  wire [M_COUNT*M_ID_WIDTH-1:0]   m_axi_awid;
  wire [M_COUNT*ADDR_WIDTH-1:0]   m_axi_awaddr;
  wire [M_COUNT*8-1:0]            m_axi_awlen;
  wire [M_COUNT*3-1:0]            m_axi_awsize;
  wire [M_COUNT*2-1:0]            m_axi_awburst;
  wire [M_COUNT-1:0]              m_axi_awlock;
  wire [M_COUNT*4-1:0]            m_axi_awcache;
  wire [M_COUNT*3-1:0]            m_axi_awprot;
  wire [M_COUNT*4-1:0]            m_axi_awqos;
  wire [M_COUNT*4-1:0]            m_axi_awregion;
  wire [M_COUNT-1:0]              m_axi_awvalid;
  wire [M_COUNT-1:0]              m_axi_awready;

  wire [M_COUNT*DATA_WIDTH-1:0]   m_axi_wdata;
  wire [M_COUNT*STRB_WIDTH-1:0]   m_axi_wstrb;
  wire [M_COUNT-1:0]              m_axi_wlast;
  wire [M_COUNT-1:0]              m_axi_wvalid;
  wire [M_COUNT-1:0]              m_axi_wready;

  wire [M_COUNT*M_ID_WIDTH-1:0]   m_axi_bid;
  wire [M_COUNT*2-1:0]            m_axi_bresp;
  wire [M_COUNT-1:0]              m_axi_bvalid;
  wire [M_COUNT-1:0]              m_axi_bready;

  wire [M_COUNT*M_ID_WIDTH-1:0]   m_axi_arid;
  wire [M_COUNT*ADDR_WIDTH-1:0]   m_axi_araddr;
  wire [M_COUNT*8-1:0]            m_axi_arlen;
  wire [M_COUNT*3-1:0]            m_axi_arsize;
  wire [M_COUNT*2-1:0]            m_axi_arburst;
  wire [M_COUNT-1:0]              m_axi_arlock;
  wire [M_COUNT*4-1:0]            m_axi_arcache;
  wire [M_COUNT*3-1:0]            m_axi_arprot;
  wire [M_COUNT*4-1:0]            m_axi_arqos;
  wire [M_COUNT*4-1:0]            m_axi_arregion;
  wire [M_COUNT-1:0]              m_axi_arvalid;
  wire [M_COUNT-1:0]              m_axi_arready;

  wire [M_COUNT*M_ID_WIDTH-1:0]   m_axi_rid;
  wire [M_COUNT*DATA_WIDTH-1:0]   m_axi_rdata;
  wire [M_COUNT*2-1:0]            m_axi_rresp;
  wire [M_COUNT-1:0]              m_axi_rlast;
  wire [M_COUNT-1:0]              m_axi_rvalid;
  wire [M_COUNT-1:0]              m_axi_rready;

  // Day cho output s_axi tu crossbar ve cac VIP master
  wire [1:0] s_axi_awready_out;
  wire [1:0] s_axi_wready_out;
  wire [7:0] s_axi_bid_out;
  wire [3:0] s_axi_bresp_out;
  wire [1:0] s_axi_bvalid_out;
  wire [1:0] s_axi_arready_out;
  wire [7:0] s_axi_rid_out;
  wire [63:0] s_axi_rdata_out;
  wire [3:0] s_axi_rresp_out;
  wire [1:0] s_axi_rlast_out;
  wire [1:0] s_axi_rvalid_out;

  assign m_vif0.awready = s_axi_awready_out[0];
  assign m_vif1.awready = s_axi_awready_out[1];
  assign m_vif0.wready = s_axi_wready_out[0];
  assign m_vif1.wready = s_axi_wready_out[1];
  
  assign m_vif0.bid = {4'd0, s_axi_bid_out[3:0]};
  assign m_vif1.bid = {4'd0, s_axi_bid_out[7:4]};
  assign m_vif0.bresp = s_axi_bresp_out[1:0];
  assign m_vif1.bresp = s_axi_bresp_out[3:2];
  assign m_vif0.bvalid = s_axi_bvalid_out[0];
  assign m_vif1.bvalid = s_axi_bvalid_out[1];

  assign m_vif0.arready = s_axi_arready_out[0];
  assign m_vif1.arready = s_axi_arready_out[1];

  assign m_vif0.rid = {4'd0, s_axi_rid_out[3:0]};
  assign m_vif1.rid = {4'd0, s_axi_rid_out[7:4]};
  assign m_vif0.rdata = s_axi_rdata_out[31:0];
  assign m_vif1.rdata = s_axi_rdata_out[63:32];
  assign m_vif0.rresp = s_axi_rresp_out[1:0];
  assign m_vif1.rresp = s_axi_rresp_out[3:2];
  assign m_vif0.rlast = s_axi_rlast_out[0];
  assign m_vif1.rlast = s_axi_rlast_out[1];
  assign m_vif0.rvalid = s_axi_rvalid_out[0];
  assign m_vif1.rvalid = s_axi_rvalid_out[1];
  assign m_vif0.buser = '0;
  assign m_vif1.buser = '0;
  assign m_vif0.ruser = '0;
  assign m_vif1.ruser = '0;

  // Tao instance AXI crossbar 2x2
  axi_crossbar #(
    .S_COUNT         (2),
    .M_COUNT         (2),
    .DATA_WIDTH      (32),
    .ADDR_WIDTH      (32),
    .STRB_WIDTH      (4),
    .S_ID_WIDTH      (4),
    .M_ID_WIDTH      (5),
    .M_REGIONS       (1),
    .M_BASE_ADDR     ({32'h8000_0000, 32'h0000_0000}),
    .M_ADDR_WIDTH    ({32'd16, 32'd16})
  ) u_crossbar (
    .clk             (clk),
    .rst             (~rst_n),

    // Input cong slave 0 & 1 (tu cac master)
    .s_axi_awid      ({m_vif1.awid[3:0], m_vif0.awid[3:0]}),
    .s_axi_awaddr    ({m_vif1.awaddr[31:0], m_vif0.awaddr[31:0]}),
    .s_axi_awlen     ({m_vif1.awlen[7:0], m_vif0.awlen[7:0]}),
    .s_axi_awsize    ({m_vif1.awsize[2:0], m_vif0.awsize[2:0]}),
    .s_axi_awburst   ({m_vif1.awburst[1:0], m_vif0.awburst[1:0]}),
    .s_axi_awlock    ({m_vif1.awlock, m_vif0.awlock}),
    .s_axi_awcache   ({m_vif1.awcache[3:0], m_vif0.awcache[3:0]}),
    .s_axi_awprot    ({m_vif1.awprot[2:0], m_vif0.awprot[2:0]}),
    .s_axi_awqos     ({m_vif1.awqos[3:0], m_vif0.awqos[3:0]}),
    .s_axi_awuser    (2'b0),
    .s_axi_awvalid   ({m_vif1.awvalid, m_vif0.awvalid}),
    .s_axi_awready   (s_axi_awready_out),

    .s_axi_wdata     ({m_vif1.wdata[31:0], m_vif0.wdata[31:0]}),
    .s_axi_wstrb     ({m_vif1.wstrb[3:0], m_vif0.wstrb[3:0]}),
    .s_axi_wlast     ({m_vif1.wlast, m_vif0.wlast}),
    .s_axi_wuser     (2'b0),
    .s_axi_wvalid    ({m_vif1.wvalid, m_vif0.wvalid}),
    .s_axi_wready    (s_axi_wready_out),

    .s_axi_bid       (s_axi_bid_out),
    .s_axi_bresp     (s_axi_bresp_out),
    .s_axi_buser     (),
    .s_axi_bvalid    (s_axi_bvalid_out),
    .s_axi_bready    ({m_vif1.bready, m_vif0.bready}),

    .s_axi_arid      ({m_vif1.arid[3:0], m_vif0.arid[3:0]}),
    .s_axi_araddr    ({m_vif1.araddr[31:0], m_vif0.araddr[31:0]}),
    .s_axi_arlen     ({m_vif1.arlen[7:0], m_vif0.arlen[7:0]}),
    .s_axi_arsize    ({m_vif1.arsize[2:0], m_vif0.arsize[2:0]}),
    .s_axi_arburst   ({m_vif1.arburst[1:0], m_vif0.arburst[1:0]}),
    .s_axi_arlock    ({m_vif1.arlock, m_vif0.arlock}),
    .s_axi_arcache   ({m_vif1.arcache[3:0], m_vif0.arcache[3:0]}),
    .s_axi_arprot    ({m_vif1.arprot[2:0], m_vif0.arprot[2:0]}),
    .s_axi_arqos     ({m_vif1.arqos[3:0], m_vif0.arqos[3:0]}),
    .s_axi_aruser    (2'b0),
    .s_axi_arvalid   ({m_vif1.arvalid, m_vif0.arvalid}),
    .s_axi_arready   (s_axi_arready_out),

    .s_axi_rid       (s_axi_rid_out),
    .s_axi_rdata     (s_axi_rdata_out),
    .s_axi_rresp     (s_axi_rresp_out),
    .s_axi_rlast     (s_axi_rlast_out),
    .s_axi_ruser     (),
    .s_axi_rvalid    (s_axi_rvalid_out),
    .s_axi_rready    ({m_vif1.rready, m_vif0.rready}),

    // Output cong master 0 & 1 (toi cac slave)
    .m_axi_awid      (m_axi_awid),
    .m_axi_awaddr    (m_axi_awaddr),
    .m_axi_awlen     (m_axi_awlen),
    .m_axi_awsize    (m_axi_awsize),
    .m_axi_awburst   (m_axi_awburst),
    .m_axi_awlock    (m_axi_awlock),
    .m_axi_awcache   (m_axi_awcache),
    .m_axi_awprot    (m_axi_awprot),
    .m_axi_awqos     (m_axi_awqos),
    .m_axi_awregion  (m_axi_awregion),
    .m_axi_awuser    (),
    .m_axi_awvalid   (m_axi_awvalid),
    .m_axi_awready   (m_axi_awready),

    .m_axi_wdata     (m_axi_wdata),
    .m_axi_wstrb     (m_axi_wstrb),
    .m_axi_wlast     (m_axi_wlast),
    .m_axi_wuser     (),
    .m_axi_wvalid    (m_axi_wvalid),
    .m_axi_wready    (m_axi_wready),

    .m_axi_bid       (m_axi_bid),
    .m_axi_bresp     (m_axi_bresp),
    .m_axi_buser     (2'b0),
    .m_axi_bvalid    (m_axi_bvalid),
    .m_axi_bready    (m_axi_bready),

    .m_axi_arid      (m_axi_arid),
    .m_axi_araddr    (m_axi_araddr),
    .m_axi_arlen     (m_axi_arlen),
    .m_axi_arsize    (m_axi_arsize),
    .m_axi_arburst   (m_axi_arburst),
    .m_axi_arlock    (m_axi_arlock),
    .m_axi_arcache   (m_axi_arcache),
    .m_axi_arprot    (m_axi_arprot),
    .m_axi_arqos     (m_axi_arqos),
    .m_axi_arregion  (m_axi_arregion),
    .m_axi_aruser    (),
    .m_axi_arvalid   (m_axi_arvalid),
    .m_axi_arready   (m_axi_arready),

    .m_axi_rid       (m_axi_rid),
    .m_axi_rdata     (m_axi_rdata),
    .m_axi_rresp     (m_axi_rresp),
    .m_axi_rlast     (m_axi_rlast),
    .m_axi_ruser     (2'b0),
    .m_axi_rvalid    (m_axi_rvalid),
    .m_axi_rready    (m_axi_rready)
  );

  axi_if s_vif0(clk, rst_n);
  axi_if s_vif1(clk, rst_n);

  // Noi VIP slave 0
  assign s_vif0.awid = m_axi_awid[M_ID_WIDTH-1:0];
  assign s_vif0.awaddr = m_axi_awaddr[ADDR_WIDTH-1:0];
  assign s_vif0.awlen = m_axi_awlen[7:0];
  assign s_vif0.awsize = m_axi_awsize[2:0];
  assign s_vif0.awburst = m_axi_awburst[1:0];
  assign s_vif0.awlock = m_axi_awlock[0];
  assign s_vif0.awcache = m_axi_awcache[3:0];
  assign s_vif0.awprot = m_axi_awprot[2:0];
  assign s_vif0.awqos = m_axi_awqos[3:0];
  assign s_vif0.awregion = m_axi_awregion[3:0];
  assign s_vif0.awuser = '0;
  assign s_vif0.awvalid = m_axi_awvalid[0];
  assign m_axi_awready[0] = s_vif0.awready;

  assign s_vif0.wdata = m_axi_wdata[DATA_WIDTH-1:0];
  assign s_vif0.wstrb = m_axi_wstrb[STRB_WIDTH-1:0];
  assign s_vif0.wlast = m_axi_wlast[0];
  assign s_vif0.wvalid = m_axi_wvalid[0];
  assign s_vif0.wuser = '0;
  assign m_axi_wready[0] = s_vif0.wready;

  assign m_axi_bid[M_ID_WIDTH-1:0] = s_vif0.bid[M_ID_WIDTH-1:0];
  assign m_axi_bresp[1:0] = s_vif0.bresp;
  assign m_axi_bvalid[0] = s_vif0.bvalid;
  assign s_vif0.bready = m_axi_bready[0];

  assign s_vif0.arid = m_axi_arid[M_ID_WIDTH-1:0];
  assign s_vif0.araddr = m_axi_araddr[ADDR_WIDTH-1:0];
  assign s_vif0.arlen = m_axi_arlen[7:0];
  assign s_vif0.arsize = m_axi_arsize[2:0];
  assign s_vif0.arburst = m_axi_arburst[1:0];
  assign s_vif0.arlock = m_axi_arlock[0];
  assign s_vif0.arcache = m_axi_arcache[3:0];
  assign s_vif0.arprot = m_axi_arprot[2:0];
  assign s_vif0.arqos = m_axi_arqos[3:0];
  assign s_vif0.arregion = m_axi_arregion[3:0];
  assign s_vif0.aruser = '0;
  assign s_vif0.arvalid = m_axi_arvalid[0];
  assign m_axi_arready[0] = s_vif0.arready;

  assign m_axi_rid[M_ID_WIDTH-1:0] = s_vif0.rid[M_ID_WIDTH-1:0];
  assign m_axi_rdata[DATA_WIDTH-1:0] = s_vif0.rdata;
  assign m_axi_rresp[1:0] = s_vif0.rresp;
  assign m_axi_rlast[0] = s_vif0.rlast;
  assign m_axi_rvalid[0] = s_vif0.rvalid;
  assign s_vif0.rready = m_axi_rready[0];

  // Noi VIP slave 1
  assign s_vif1.awid = m_axi_awid[2*M_ID_WIDTH-1:M_ID_WIDTH];
  assign s_vif1.awaddr = m_axi_awaddr[2*ADDR_WIDTH-1:ADDR_WIDTH];
  assign s_vif1.awlen = m_axi_awlen[15:8];
  assign s_vif1.awsize = m_axi_awsize[5:3];
  assign s_vif1.awburst = m_axi_awburst[3:2];
  assign s_vif1.awlock = m_axi_awlock[1];
  assign s_vif1.awcache = m_axi_awcache[7:4];
  assign s_vif1.awprot = m_axi_awprot[5:3];
  assign s_vif1.awqos = m_axi_awqos[7:4];
  assign s_vif1.awregion = m_axi_awregion[7:4];
  assign s_vif1.awuser = '0;
  assign s_vif1.awvalid = m_axi_awvalid[1];
  assign m_axi_awready[1] = s_vif1.awready;

  assign s_vif1.wdata = m_axi_wdata[63:32];
  assign s_vif1.wstrb = m_axi_wstrb[7:4];
  assign s_vif1.wlast = m_axi_wlast[1];
  assign s_vif1.wvalid = m_axi_wvalid[1];
  assign s_vif1.wuser = '0;
  assign m_axi_wready[1] = s_vif1.wready;

  assign m_axi_bid[2*M_ID_WIDTH-1:M_ID_WIDTH] = s_vif1.bid[M_ID_WIDTH-1:0];
  assign m_axi_bresp[3:2] = s_vif1.bresp;
  assign m_axi_bvalid[1] = s_vif1.bvalid;
  assign s_vif1.bready = m_axi_bready[1];

  assign s_vif1.arid = m_axi_arid[2*M_ID_WIDTH-1:M_ID_WIDTH];
  assign s_vif1.araddr = m_axi_araddr[2*ADDR_WIDTH-1:ADDR_WIDTH];
  assign s_vif1.arlen = m_axi_arlen[15:8];
  assign s_vif1.arsize = m_axi_arsize[5:3];
  assign s_vif1.arburst = m_axi_arburst[3:2];
  assign s_vif1.arlock = m_axi_arlock[1];
  assign s_vif1.arcache = m_axi_arcache[7:4];
  assign s_vif1.arprot = m_axi_arprot[5:3];
  assign s_vif1.arqos = m_axi_arqos[7:4];
  assign s_vif1.arregion = m_axi_arregion[7:4];
  assign s_vif1.aruser = '0;
  assign s_vif1.arvalid = m_axi_arvalid[1];
  assign m_axi_arready[1] = s_vif1.arready;

  assign m_axi_rid[2*M_ID_WIDTH-1:M_ID_WIDTH] = s_vif1.rid[M_ID_WIDTH-1:0];
  assign m_axi_rdata[63:32] = s_vif1.rdata;
  assign m_axi_rresp[3:2] = s_vif1.rresp;
  assign m_axi_rlast[1] = s_vif1.rlast;
  assign m_axi_rvalid[1] = s_vif1.rvalid;
  assign s_vif1.rready = m_axi_rready[1];

  // Thiet lap UVM config DB va bat dau test
  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "m_vif1", m_vif1);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_slave_if_0", s_vif0);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_slave_if_1", s_vif1);
  end

endmodule
