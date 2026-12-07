// Testbench cho bridge ahb_2_apb cua Lattice: VIP master AHB, VIP slave APB lam bo nho.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

`include "apb_if.sv"
import ahb_pkg::*;
`include "ahb_tb_harness.sv"
import apb_pkg::*;

`include "ahb_base_test.sv"
`include "lattice_ahb2apb_tests.sv"

module tb_top;

  logic HCLK;
  logic HRESETn;

  // clock, reset, run_test va timeout: ahb_tb_harness (bus master dang ky ten "vif")
  // Interface AHB-Lite cho VIP master
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(40), .TIMEOUT_NS(2_000_000)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Day output cua DUT (phia AHB slave)
  wire        dut_hreadyout;
  wire        dut_hresp;
  wire [31:0] dut_hrdata;

  // Noi output cua DUT nguoc ve VIF AHB
  assign vif.HRDATA = dut_hrdata;
  assign vif.HREADY = dut_hreadyout;
  assign vif.HRESP  = dut_hresp;

  // Day bus APB giua DUT va VIP slave APB active
  wire        apb_psel;
  wire [31:0] apb_paddr;
  wire        apb_pwrite;
  wire [31:0] apb_pwdata;
  wire        apb_penable;
  wire [31:0] apb_prdata;
  wire        apb_pready;
  wire        apb_pslverr;

  // Interface APB cho VIP slave
  apb_if apb_bus_slave(HCLK, HRESETn);

  assign apb_bus_slave.PSEL    = apb_psel;
  assign apb_bus_slave.PENABLE = apb_penable;
  assign apb_bus_slave.PADDR   = apb_paddr;
  assign apb_bus_slave.PWRITE  = apb_pwrite;
  assign apb_bus_slave.PWDATA  = apb_pwdata;
  assign apb_bus_slave.PSTRB   = 4'hF; // mac dinh moi byte deu active cho APB3
  assign apb_bus_slave.PPROT   = 3'h0;

  assign apb_prdata  = apb_bus_slave.PRDATA;
  assign apb_pready  = apb_bus_slave.PREADY;
  assign apb_pslverr = apb_bus_slave.PSLVERR;

  // Tao instance DUT bridge ahb_2_apb cua Lattice
  ahb_2_apb u_dut (
    .clk_i            (HCLK),
    .rst_n_i          (HRESETn),
    // Interface AHB slave
    .ahbl_hsel_i      (1'b1),
    .ahbl_hready_i    (dut_hreadyout),
    .ahbl_haddr_i     (vif.HADDR),
    .ahbl_hburst_i    (vif.HBURST),
    .ahbl_hsize_i     (vif.HSIZE),
    .ahbl_hmastlock_i (vif.HMASTLOCK),
    .ahbl_hprot_i     (vif.HPROT),
    .ahbl_htrans_i    (vif.HTRANS),
    .ahbl_hwdata_i    (vif.HWDATA),
    .ahbl_hwrite_i    (vif.HWRITE),
    .ahbl_hreadyout_o (dut_hreadyout),
    .ahbl_hresp_o     (dut_hresp),
    .ahbl_hrdata_o    (dut_hrdata),
    // Interface APB master
    .apb_pready_i     (apb_pready),
    .apb_pslverr_i    (apb_pslverr),
    .apb_prdata_i     (apb_prdata),
    .apb_psel_o       (apb_psel),
    .apb_paddr_o      (apb_paddr),
    .apb_pwrite_o     (apb_pwrite),
    .apb_pwdata_o     (apb_pwdata),
    .apb_penable_o    (apb_penable)
  );

  // UVM config_db + run_test
  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif_slave_0", apb_bus_slave);
    if ($test$plusargs("DUMP")) begin $dumpfile("dump.vcd"); $dumpvars(0, tb_top); end
  end

endmodule : tb_top
