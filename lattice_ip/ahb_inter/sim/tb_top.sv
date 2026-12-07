// Testbench cho ahb_inter cua Lattice: hai VIP master AHB, hai VIP slave AHB lam bo nho.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

import ahb_pkg::*;
`include "ahb_tb_harness.sv"

`include "ahb_base_test.sv"
`include "lattice_ahb_inter_tests.sv"

module tb_top;

  logic HCLK;
  logic HRESETn;

  // clock, reset, run_test va timeout: ahb_tb_harness (bus master dang ky ten "vif")
  // Interface AHB-Lite cho VIP master (noi vao cong S00 cua interconnect)
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(40), .TIMEOUT_NS(2_000_000)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Phia S00: noi VIP master vao cong slave 0 cua interconnect
  wire        s00_hreadyout;
  wire        s00_hresp;
  wire [31:0] s00_hrdata;

  assign vif.HRDATA = s00_hrdata;
  assign vif.HREADY = s00_hreadyout;
  assign vif.HRESP  = s00_hresp;

  // Phia S01: VIP master thu hai tren cong slave 1 cua interconnect
  ahb_if s01_bus(HCLK, HRESETn);
  wire        s01_hreadyout;
  wire        s01_hresp;
  wire [31:0] s01_hrdata;

  assign s01_bus.HRDATA = s01_hrdata;
  assign s01_bus.HREADY = s01_hreadyout;
  assign s01_bus.HRESP  = s01_hresp;

  // Bank bo nho phia sau M00 (base 0x0000_0000, 1KB)
  ahb_if m00_bus(HCLK, HRESETn);

  wire        m00_hsel;
  wire [31:0] m00_haddr;
  wire [2:0]  m00_hburst;
  wire [2:0]  m00_hsize;
  wire        m00_hmastlock;
  wire [3:0]  m00_hprot;
  wire [1:0]  m00_htrans;
  wire [31:0] m00_hwdata;
  wire        m00_hwrite;
  wire        m00_hready_out;
  wire        m00_hready;
  wire        m00_hresp;
  wire [31:0] m00_hrdata;

  // Output M00 cua interconnect -> cac tin hieu master cua m00_bus
  // Ghi chu: VIP slave nhan input kieu master (HADDR, HTRANS, ...) va lai output kieu slave (HREADY, HRESP, HRDATA)
  assign m00_bus.HADDR     = m00_haddr;
  assign m00_bus.HBURST    = m00_hburst;
  assign m00_bus.HSIZE     = m00_hsize;
  assign m00_bus.HMASTLOCK = m00_hmastlock;
  assign m00_bus.HPROT     = m00_hprot;
  assign m00_bus.HTRANS    = m00_htrans;
  assign m00_bus.HWDATA    = m00_hwdata;
  assign m00_bus.HWRITE    = m00_hwrite;

  // Output cua VIP slave -> M00 cua interconnect (HREADYOUT); interconnect lai
  // HREADY cua bus cho slave (ahbl_m00_hready_mstr_o) va HSEL cua no
  assign m00_hready        = m00_bus.HREADYOUT;
  assign m00_bus.HREADY    = m00_hready_out;
  assign m00_bus.HSEL      = m00_hsel;
  assign m00_hresp         = m00_bus.HRESP;
  assign m00_hrdata        = m00_bus.HRDATA;

  // Bank bo nho phia sau M01 (base 0x0000_2000, 1KB)
  ahb_if m01_bus(HCLK, HRESETn);

  wire        m01_hsel;
  wire [31:0] m01_haddr;
  wire [2:0]  m01_hburst;
  wire [2:0]  m01_hsize;
  wire        m01_hmastlock;
  wire [3:0]  m01_hprot;
  wire [1:0]  m01_htrans;
  wire [31:0] m01_hwdata;
  wire        m01_hwrite;
  wire        m01_hready_out;
  wire        m01_hready;
  wire        m01_hresp;
  wire [31:0] m01_hrdata;

  assign m01_bus.HADDR     = m01_haddr;
  assign m01_bus.HBURST    = m01_hburst;
  assign m01_bus.HSIZE     = m01_hsize;
  assign m01_bus.HMASTLOCK = m01_hmastlock;
  assign m01_bus.HPROT     = m01_hprot;
  assign m01_bus.HTRANS    = m01_htrans;
  assign m01_bus.HWDATA    = m01_hwdata;
  assign m01_bus.HWRITE    = m01_hwrite;

  assign m01_hready        = m01_bus.HREADYOUT;
  assign m01_bus.HREADY    = m01_hready_out;
  assign m01_bus.HSEL      = m01_hsel;
  assign m01_hresp         = m01_bus.HRESP;
  assign m01_hrdata        = m01_bus.HRDATA;

  // Tao instance DUT ahb_inter cua Lattice
  ahb_inter u_dut (
    .ahbl_hclk_i    (HCLK),
    .ahbl_hresetn_i (HRESETn),

    // S00: noi voi VIP master
    .ahbl_s00_hsel_slv_i      (1'b1),
    .ahbl_s00_haddr_slv_i     (vif.HADDR),
    .ahbl_s00_hburst_slv_i    (vif.HBURST),
    .ahbl_s00_hsize_slv_i     (vif.HSIZE),
    .ahbl_s00_hmastlock_slv_i (vif.HMASTLOCK),
    .ahbl_s00_hprot_slv_i     (vif.HPROT),
    .ahbl_s00_htrans_slv_i    (vif.HTRANS),
    .ahbl_s00_hwdata_slv_i    (vif.HWDATA),
    .ahbl_s00_hwrite_slv_i    (vif.HWRITE),
    .ahbl_s00_hready_slv_i    (s00_hreadyout),
    .ahbl_s00_hreadyout_slv_o (s00_hreadyout),
    .ahbl_s00_hresp_slv_o     (s00_hresp),
    .ahbl_s00_hrdata_slv_o    (s00_hrdata),

    // S01: noi voi VIP master thu hai
    .ahbl_s01_hsel_slv_i      (1'b1),
    .ahbl_s01_haddr_slv_i     (s01_bus.HADDR),
    .ahbl_s01_hburst_slv_i    (s01_bus.HBURST),
    .ahbl_s01_hsize_slv_i     (s01_bus.HSIZE),
    .ahbl_s01_hmastlock_slv_i (s01_bus.HMASTLOCK),
    .ahbl_s01_hprot_slv_i     (s01_bus.HPROT),
    .ahbl_s01_htrans_slv_i    (s01_bus.HTRANS),
    .ahbl_s01_hwdata_slv_i    (s01_bus.HWDATA),
    .ahbl_s01_hwrite_slv_i    (s01_bus.HWRITE),
    .ahbl_s01_hready_slv_i    (s01_hreadyout),
    .ahbl_s01_hreadyout_slv_o (s01_hreadyout),
    .ahbl_s01_hresp_slv_o     (s01_hresp),
    .ahbl_s01_hrdata_slv_o    (s01_hrdata),

    // M00: bank bo nho 0 phia sau
    .ahbl_m00_hsel_mstr_o      (m00_hsel),
    .ahbl_m00_haddr_mstr_o     (m00_haddr),
    .ahbl_m00_hburst_mstr_o    (m00_hburst),
    .ahbl_m00_hsize_mstr_o     (m00_hsize),
    .ahbl_m00_hmastlock_mstr_o (m00_hmastlock),
    .ahbl_m00_hprot_mstr_o     (m00_hprot),
    .ahbl_m00_htrans_mstr_o    (m00_htrans),
    .ahbl_m00_hwdata_mstr_o    (m00_hwdata),
    .ahbl_m00_hwrite_mstr_o    (m00_hwrite),
    .ahbl_m00_hready_mstr_o    (m00_hready_out),
    .ahbl_m00_hready_mstr_i    (m00_hready),
    .ahbl_m00_hresp_mstr_i     (m00_hresp),
    .ahbl_m00_hrdata_mstr_i    (m00_hrdata),

    // M01: bank bo nho 1 phia sau
    .ahbl_m01_hsel_mstr_o      (m01_hsel),
    .ahbl_m01_haddr_mstr_o     (m01_haddr),
    .ahbl_m01_hburst_mstr_o    (m01_hburst),
    .ahbl_m01_hsize_mstr_o     (m01_hsize),
    .ahbl_m01_hmastlock_mstr_o (m01_hmastlock),
    .ahbl_m01_hprot_mstr_o     (m01_hprot),
    .ahbl_m01_htrans_mstr_o    (m01_htrans),
    .ahbl_m01_hwdata_mstr_o    (m01_hwdata),
    .ahbl_m01_hwrite_mstr_o    (m01_hwrite),
    .ahbl_m01_hready_mstr_o    (m01_hready_out),
    .ahbl_m01_hready_mstr_i    (m01_hready),
    .ahbl_m01_hresp_mstr_i     (m01_hresp),
    .ahbl_m01_hrdata_mstr_i    (m01_hrdata)
  );

  // UVM config_db + run_test
  initial begin
    m00_bus.hready_from_slave = 0;   // HREADY lay tu interconnect
    m01_bus.hready_from_slave = 0;
    // cac bus phia sau interconnect: VIP slave 1 va 2 tra loi o do (ACTIVE)
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_slave_if_1", m00_bus);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_slave_if_2", m01_bus);
    // bus cua master thu hai (S01)
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_vif_1", s01_bus);
    if ($test$plusargs("DUMP")) begin $dumpfile("dump.vcd"); $dumpvars(0, tb_top); end
  end

endmodule : tb_top
