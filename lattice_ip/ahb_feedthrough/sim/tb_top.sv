// Testbench cho ahb_feedthrough cua Lattice: VIP master AHB, VIP slave AHB lam bo nho.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

import ahb_pkg::*;
`include "ahb_tb_harness.sv"

`include "ahb_base_test.sv"
`include "ahb_generic_tests.sv"          // cac test generic cua VIP AHB
`include "lattice_ahb_feed_tests.sv"

module tb_top;

  logic HCLK;
  logic HRESETn;

  // clock, reset, run_test va timeout: ahb_tb_harness (bus master dang ky ten "vif")
  // Interface AHB-Lite cho VIP master (phia truoc)
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(40), .TIMEOUT_NS(2_000_000)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Interface AHB-Lite cho VIP slave (phia sau)
  ahb_if vif_slave(HCLK, HRESETn);

  wire [31:0] dut_haddr_mstr;
  wire [2:0]  dut_hburst_mstr;
  wire [2:0]  dut_hsize_mstr;
  wire        dut_hmastlock_mstr;
  wire [3:0]  dut_hprot_mstr;
  wire [1:0]  dut_htrans_mstr;
  wire [31:0] dut_hwdata_mstr;
  wire        dut_hwrite_mstr;

  // Lai interface cua VIP slave tu output cua DUT
  assign vif_slave.HADDR     = dut_haddr_mstr;
  assign vif_slave.HBURST    = dut_hburst_mstr;
  assign vif_slave.HSIZE     = dut_hsize_mstr;
  assign vif_slave.HMASTLOCK = dut_hmastlock_mstr;
  assign vif_slave.HPROT     = dut_hprot_mstr;
  assign vif_slave.HTRANS    = dut_htrans_mstr;
  assign vif_slave.HWDATA    = dut_hwdata_mstr;
  assign vif_slave.HWRITE    = dut_hwrite_mstr;

  // Output phia slave cua DUT
  wire        dut_hreadyout_slv;
  wire        dut_hresp_slv;
  wire [31:0] dut_hrdata_slv;

  assign vif.HRDATA = dut_hrdata_slv;
  assign vif.HREADY = dut_hreadyout_slv;
  assign vif.HRESP  = dut_hresp_slv;

  // Tao instance DUT ahb_feedthrough cua Lattice
  ahb_feedthrough u_dut (
    // Phia slave (VIP master lai cac tin hieu nay)
    .ahbl_hsel_slv_i      (1'b1),
    .ahbl_haddr_slv_i     (vif.HADDR),
    .ahbl_hburst_slv_i    (vif.HBURST),
    .ahbl_hsize_slv_i     (vif.HSIZE),
    .ahbl_hmastlock_slv_i (vif.HMASTLOCK),
    .ahbl_hprot_slv_i     (vif.HPROT),
    .ahbl_htrans_slv_i    (vif.HTRANS),
    .ahbl_hwdata_slv_i    (vif.HWDATA),
    .ahbl_hwrite_slv_i    (vif.HWRITE),
    .ahbl_hready_slv_i    (dut_hreadyout_slv),
    .ahbl_hreadyout_slv_o (dut_hreadyout_slv),
    .ahbl_hresp_slv_o     (dut_hresp_slv),
    .ahbl_hrdata_slv_o    (dut_hrdata_slv),
    // Phia master (di xuong mo hinh bo nho)
    .ahbl_haddr_mstr_o    (dut_haddr_mstr),
    .ahbl_hburst_mstr_o   (dut_hburst_mstr),
    .ahbl_hsize_mstr_o    (dut_hsize_mstr),
    .ahbl_hmastlock_mstr_o(dut_hmastlock_mstr),
    .ahbl_hprot_mstr_o    (dut_hprot_mstr),
    .ahbl_htrans_mstr_o   (dut_htrans_mstr),
    .ahbl_hwdata_mstr_o   (dut_hwdata_mstr),
    .ahbl_hwrite_mstr_o   (dut_hwrite_mstr),
    // DUT doc response tu VIP slave
    .ahbl_hready_mstr_i   (vif_slave.HREADY),
    .ahbl_hresp_mstr_i    (vif_slave.HRESP),
    .ahbl_hrdata_mstr_i   (vif_slave.HRDATA)
  );

  // UVM config_db + run_test
  initial begin
    // bus phia sau DUT: VIP slave 0 tra loi o do (ACTIVE) trong moi test
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_slave_if_0", vif_slave);
    if ($test$plusargs("DUMP")) begin $dumpfile("dump.vcd"); $dumpvars(0, tb_top); end
  end

endmodule : tb_top
