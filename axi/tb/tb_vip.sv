`timescale 1ns/1ps

// VIP master AXI noi voi VIP slave AXI active, khong co RTL.
import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_base_test.sv"
`include "axi_sanity_test.sv"
`include "axi_mixed_burst_test.sv"
`include "axi_unaligned_narrow_test.sv"
`include "axi_vip_tests.sv"
`include "axi_feature_tests.sv"
`include "axi_random_test.sv"
`include "axi_generic_tests.sv"

module tb_vip;

  logic aclk;
  logic aresetn;

  // clock, reset (+VIP_RESET_AT=<ns>: reset bus giua test), config_db
  // va run_test: axi_tb_harness
  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(20)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

endmodule
