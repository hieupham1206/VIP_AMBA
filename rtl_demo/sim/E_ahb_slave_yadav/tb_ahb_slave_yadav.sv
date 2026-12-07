// Testbench cho slave AHB-Lite cua S. Yadav (co loi san).

`timescale 1ns/1ps
`include "ahb_tb_harness.sv"

import uvm_pkg::*;
`include "uvm_macros.svh"

import ahb_pkg::*;

package ahb_slave_yadav_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import ahb_pkg::*;

  `include "ahb_base_test.sv"
  `include "ahb_slave_yadav_tests.sv"
endpackage : ahb_slave_yadav_test_pkg

module tb_ahb_slave_yadav;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import ahb_pkg::*;
  import ahb_slave_yadav_test_pkg::*;

  logic HCLK;
  logic HRESETn;

  // clock, reset, config_db va run_test: ahb_tb_harness
  // Interface AHB-Lite
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(20)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  wire [31:0] dut_hrdata;
  wire        dut_hready;
  wire        dut_hresp;

  assign vif.HRDATA = dut_hrdata;
  assign vif.HREADY = dut_hready;
  assign vif.HRESP  = dut_hresp;

  // Tao instance slave AHB-Lite co loi cua Sahithi Yadav
  AHB_Lite_Slave u_slave (
    .HCLK    (HCLK),
    .HRESETn (HRESETn),
    .HADDR   (vif.HADDR),
    .HWDATA  (vif.HWDATA),
    .HWRITE  (vif.HWRITE),
    .HTRANS  (vif.HTRANS),
    .HRDATA  (dut_hrdata),
    .HREADY  (dut_hready),
    .HRESP   (dut_hresp)
  );

endmodule
