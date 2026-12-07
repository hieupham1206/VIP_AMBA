// Testbench cho bridge AXI->AHB cua KasuganoSoraaa, phia sau la VIP slave AHB.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_to_ahb_tests.sv"

module tb_axi_to_ahb;

  logic clk;
  logic rst_n;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  // Interface cho VIP master AXI: du lieu 64 bit giong bridge (+define+AXI_IF_DATA_WIDTH=64)
  axi_if vif(clk, rst_n);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(clk), .aresetn(rst_n), .bus(vif));

  // Day bus AHB
  wire [31:0] haddr;
  wire [1:0]  htrans;
  wire        hwrite;
  wire [2:0]  hsize;
  wire [2:0]  hburst;
  wire [63:0] hwdata;
  wire        hbusreq;
  wire        hlock;
  wire [63:0] hrdata;
  wire        hready;
  wire [1:0]  hresp;

  wire [7:0] bridge_bid;
  wire [7:0] bridge_rid;
  assign vif.bid = bridge_bid;
  assign vif.rid = bridge_rid;

  // Tao instance top cua bridge AXI2AHB cua KasuganoSoraaa
  axi2ahb_bridge_top u_bridge (
    .aclk     (clk),
    .aresetn  (rst_n),
    .hclk     (clk),
    .hresetn  (rst_n),

    // Kenh dia chi ghi AXI
    .awid     (vif.awid),
    .awaddr   (vif.awaddr),
    .awlen    (vif.awlen),
    .awsize   (vif.awsize),
    .awburst  (vif.awburst),
    .awvalid  (vif.awvalid),
    .awready  (vif.awready),

    // Kenh du lieu ghi AXI
    .wid      (vif.awid),
    .wdata    (vif.wdata),
    .wstrb    (vif.wstrb),
    .wlast    (vif.wlast),
    .wvalid   (vif.wvalid),
    .wready   (vif.wready),

    // Kenh dia chi doc AXI
    .arid     (vif.arid),
    .araddr   (vif.araddr),
    .arlen    (vif.arlen),
    .arsize   (vif.arsize),
    .arburst  (vif.arburst),
    .arvalid  (vif.arvalid),
    .arready  (vif.arready),

    // Kenh response ghi AXI
    .bid      (bridge_bid),
    .bresp    (vif.bresp),
    .bvalid   (vif.bvalid),
    .bready   (vif.bready),

    // Kenh response doc AXI
    .rid      (bridge_rid),
    .rdata    (vif.rdata),
    .rresp    (vif.rresp),
    .rlast    (vif.rlast),
    .rvalid   (vif.rvalid),
    .rready   (vif.rready),

    // Output phia AHB master
    .haddr    (haddr),
    .htrans   (htrans),
    .hwrite   (hwrite),
    .hsize    (hsize),
    .hburst   (hburst),
    .hwdata   (hwdata),
    .hbusreq  (hbusreq),
    .hlock    (hlock),

    // Input phia AHB master
    .hrdata   (hrdata),
    .hready   (hready),
    .hresp    (hresp),
    .hgrant   (1'b1),
    .hmaster  (4'b0000)
  );

  // Interface VIP AHB-Lite cho phia slave: du lieu 64 bit giong bridge
  // (+define+AHB_IF_DATA_WIDTH=64)
  ahb_if ahb_vif(clk, rst_n);

  assign ahb_vif.HADDR     = haddr;
  assign ahb_vif.HTRANS    = htrans;
  assign ahb_vif.HWRITE    = hwrite;
  assign ahb_vif.HSIZE     = hsize;
  assign ahb_vif.HBURST    = hburst;
  assign ahb_vif.HWDATA    = hwdata;
  assign ahb_vif.HPROT     = 4'h0;
  assign ahb_vif.HMASTLOCK = hlock;

  assign hrdata = ahb_vif.HRDATA;
  assign hready = ahb_vif.HREADY;
  assign hresp  = ahb_vif.HRESP;

  // Thiet lap UVM config DB va bat dau test
  initial begin
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_vif", ahb_vif);
  end

endmodule
