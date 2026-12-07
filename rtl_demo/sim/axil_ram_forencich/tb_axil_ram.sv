`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"
`include "axil_ram_tests.sv"

module tb_axil_ram;
  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  axil_ram #(.DATA_WIDTH(32), .ADDR_WIDTH(16), .STRB_WIDTH(4), .PIPELINE_OUTPUT(0)) u_axil_ram (
    .clk            (aclk),
    .rst            (~aresetn),
    .s_axil_awaddr  (vif.awaddr[15:0]),
    .s_axil_awprot  (vif.awprot),
    .s_axil_awvalid (vif.awvalid),
    .s_axil_awready (vif.awready),
    .s_axil_wdata   (vif.wdata),
    .s_axil_wstrb   (vif.wstrb),
    .s_axil_wvalid  (vif.wvalid),
    .s_axil_wready  (vif.wready),
    .s_axil_bresp   (vif.bresp),
    .s_axil_bvalid  (vif.bvalid),
    .s_axil_bready  (vif.bready),
    .s_axil_araddr  (vif.araddr[15:0]),
    .s_axil_arprot  (vif.arprot),
    .s_axil_arvalid (vif.arvalid),
    .s_axil_arready (vif.arready),
    .s_axil_rdata   (vif.rdata),
    .s_axil_rresp   (vif.rresp),
    .s_axil_rvalid  (vif.rvalid),
    .s_axil_rready  (vif.rready)
  );
  assign vif.bid   = vif.awid;
  assign vif.rid   = vif.arid;
  assign vif.rlast = 1'b1;

endmodule
