// Testbench cho apb_feed cua Lattice: VIP master APB, VIP slave APB lam bo nho.

`timescale 1ns/1ps

`include "apb_if.sv"
`include "apb_tb_harness.sv"

package apb_feed_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_base_test.sv"
  `include "apb_generic_tests.sv"          // cac test generic cua VIP APB
  `include "lattice_apb_feed_tests.sv"
endpackage : apb_feed_test_pkg

module tb_top;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_feed_test_pkg::*;

  parameter int ADDR_WIDTH = 32;
  parameter int DATA_WIDTH = 32;
  parameter int CLK_PERIOD = 10;

  logic PCLK;
  logic PRESETn;

  // clock, reset, run_test va timeout: apb_tb_harness (interface dang ky ten "vif")

  // Interface APB4 cho VIP master
  apb_if apb_bus (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );

  apb_tb_harness #(.CLK_PERIOD(CLK_PERIOD), .TIMEOUT_NS(2_000_000)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_bus));

  // Interface APB phia sau cho VIP slave
  apb_if apb_bus_slave(PCLK, PRESETn);

  wire        mstr_penable;
  wire        mstr_psel;
  wire        mstr_pwrite;
  wire [9:0]  mstr_paddr;
  wire [31:0] mstr_pwdata;

  // Lai interface cua VIP slave tu output cua DUT
  assign apb_bus_slave.PADDR   = {22'h0, mstr_paddr};
  assign apb_bus_slave.PSEL    = mstr_psel;
  assign apb_bus_slave.PENABLE = mstr_penable;
  assign apb_bus_slave.PWRITE  = mstr_pwrite;
  assign apb_bus_slave.PWDATA  = mstr_pwdata;
  assign apb_bus_slave.PSTRB   = apb_bus.PSTRB; // Chuyen PSTRB cua master qua
  assign apb_bus_slave.PPROT   = apb_bus.PPROT; // Chuyen PPROT cua master qua

  // Output phia slave cua DUT (quay ve VIP)
  wire [31:0] slv_prdata;
  wire        slv_pready;
  wire        slv_pslverr;

  assign apb_bus.PRDATA  = slv_prdata;
  assign apb_bus.PREADY  = slv_pready;
  assign apb_bus.PSLVERR = slv_pslverr;

  // Tao instance DUT apb_feed cua Lattice
  apb_feed u_dut (
    // Phia slave (VIP master)
    .apb_penable_slv_i (apb_bus.PENABLE),
    .apb_psel_slv_i    (apb_bus.PSEL),
    .apb_pwrite_slv_i  (apb_bus.PWRITE),
    .apb_paddr_slv_i   (apb_bus.PADDR[9:0]),
    .apb_pwdata_slv_i  (apb_bus.PWDATA),
    .apb_pready_slv_o  (slv_pready),
    .apb_pslverr_slv_o (slv_pslverr),
    .apb_prdata_slv_o  (slv_prdata),
    // Phia master (di xuong VIP slave)
    .apb_penable_mstr_o (mstr_penable),
    .apb_psel_mstr_o    (mstr_psel),
    .apb_pwrite_mstr_o  (mstr_pwrite),
    .apb_paddr_mstr_o   (mstr_paddr),
    .apb_pwdata_mstr_o  (mstr_pwdata),
    .apb_pready_mstr_i  (apb_bus_slave.PREADY),
    .apb_pslverr_mstr_i (apb_bus_slave.PSLVERR),
    .apb_prdata_mstr_i  (apb_bus_slave.PRDATA)
  );

  // UVM config_db + run_test
  initial begin
    // Cau hinh cho VIP slave
    // bus phia sau DUT: VIP slave 0 tra loi o do (ACTIVE) trong moi test
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_slave_if_0", apb_bus_slave);
  end

endmodule : tb_top
