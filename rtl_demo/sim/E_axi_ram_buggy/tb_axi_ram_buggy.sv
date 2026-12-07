// Testbench cho axi_ram_buggy (RAM AXI4 co loi cai san).

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

package axi_ram_buggy_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;

  `include "axi_base_test.sv"
  `include "axi_ram_buggy_tests.sv"
endpackage : axi_ram_buggy_test_pkg

module tb_axi_ram_buggy;
  // Cong ID cua DUT rong 4 bit, axi_if mang 8 bit (axi_agent_cfg.id_width = 4)
  wire [3:0] dut_bid, dut_rid;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;
  import axi_ram_buggy_test_pkg::*;

  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  // Interface AXI4
  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Tao instance RAM AXI4 co loi
  axi_ram_buggy #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(32),
    .ID_WIDTH(4)
  ) u_axi_ram_buggy (
    .clk      (aclk),
    .rst_n    (aresetn),

    // Kenh dia chi ghi
    .awid     (vif.awid[3:0]),
    .awaddr   (vif.awaddr),
    .awlen    (vif.awlen),
    .awburst  (vif.awburst),
    .awvalid  (vif.awvalid),
    .awready  (vif.awready),

    // Kenh du lieu ghi
    .wdata    (vif.wdata),
    .wstrb    (vif.wstrb),
    .wlast    (vif.wlast),
    .wvalid   (vif.wvalid),
    .wready   (vif.wready),

    // Kenh response ghi
    .bid      (dut_bid),
    .bresp    (vif.bresp),
    .bvalid   (vif.bvalid),
    .bready   (vif.bready),

    // Kenh dia chi doc
    .arid     (vif.arid[3:0]),
    .araddr   (vif.araddr),
    .arlen    (vif.arlen),
    .arburst  (vif.arburst),
    .arvalid  (vif.arvalid),
    .arready  (vif.arready),

    // Kenh du lieu doc
    .rid      (dut_rid),
    .rdata    (vif.rdata),
    .rresp    (vif.rresp),
    .rlast    (vif.rlast),
    .rvalid   (vif.rvalid),
    .rready   (vif.rready)
  );

  // Thiet lap UVM config DB va bat dau test

  assign vif.bid = {4'h0, dut_bid};
  assign vif.rid = {4'h0, dut_rid};

endmodule
