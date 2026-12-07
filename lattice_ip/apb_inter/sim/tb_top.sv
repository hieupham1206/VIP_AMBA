// Testbench cho apb_inter cua Lattice: hai VIP master APB, hai VIP slave APB lam bo nho.

`timescale 1ns/1ps

`include "apb_if.sv"
`include "apb_tb_harness.sv"

package apb_inter_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_base_test.sv"
  `include "lattice_apb_inter_tests.sv"
endpackage : apb_inter_test_pkg

module tb_top;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_inter_test_pkg::*;

  parameter int ADDR_WIDTH = 32;
  parameter int DATA_WIDTH = 32;
  parameter int CLK_PERIOD = 10;

  logic PCLK;
  logic PRESETn;

  // clock, reset, run_test va timeout: apb_tb_harness (interface dang ky ten "vif")

  // Interface APB4 cho VIP master (noi vao cong S00)
  apb_if apb_bus (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );

  apb_tb_harness #(.CLK_PERIOD(CLK_PERIOD), .TIMEOUT_NS(2_000_000)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_bus));

  // Output phia slave S00 (quay ve VIP)
  wire [31:0] s00_prdata;
  wire        s00_pready;
  wire        s00_pslverr;

  assign apb_bus.PRDATA  = s00_prdata;
  assign apb_bus.PREADY  = s00_pready;
  assign apb_bus.PSLVERR = s00_pslverr;

  // S01: VIP master thu hai (bus "apb_if_1")
  apb_if s01_bus (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );
  wire [31:0] s01_prdata;
  wire        s01_pready;
  wire        s01_pslverr;

  assign s01_bus.PRDATA  = s01_prdata;
  assign s01_bus.PREADY  = s01_pready;
  assign s01_bus.PSLVERR = s01_pslverr;

  // Bank bo nho APB phia sau M00 (base 0x0000_0000, 1KB)
  apb_if m00_bus(PCLK, PRESETn);

  wire        m00_psel;
  wire [31:0] m00_paddr;
  wire        m00_pwrite;
  wire [31:0] m00_pwdata;
  wire        m00_penable;

  assign m00_bus.PSEL    = m00_psel;
  assign m00_bus.PADDR   = m00_paddr;
  assign m00_bus.PWRITE  = m00_pwrite;
  assign m00_bus.PWDATA  = m00_pwdata;
  assign m00_bus.PENABLE = m00_penable;
  assign m00_bus.PSTRB   = 4'hF;
  assign m00_bus.PPROT   = 3'h0;

  wire [31:0] m00_prdata  = m00_bus.PRDATA;
  wire        m00_pready  = m00_bus.PREADY;
  wire        m00_pslverr = m00_bus.PSLVERR;

  // Bank bo nho APB phia sau M01 (base 0x0000_0400, 1KB)
  apb_if m01_bus(PCLK, PRESETn);

  wire        m01_psel;
  wire [31:0] m01_paddr;
  wire        m01_pwrite;
  wire [31:0] m01_pwdata;
  wire        m01_penable;

  assign m01_bus.PSEL    = m01_psel;
  assign m01_bus.PADDR   = m01_paddr;
  assign m01_bus.PWRITE  = m01_pwrite;
  assign m01_bus.PWDATA  = m01_pwdata;
  assign m01_bus.PENABLE = m01_penable;
  assign m01_bus.PSTRB   = 4'hF;
  assign m01_bus.PPROT   = 3'h0;

  wire [31:0] m01_prdata  = m01_bus.PRDATA;
  wire        m01_pready  = m01_bus.PREADY;
  wire        m01_pslverr = m01_bus.PSLVERR;

  // Tao instance DUT apb_inter cua Lattice
  apb_inter u_dut (
    .apb_pclk_i    (PCLK),
    .apb_presetn_i (PRESETn),

    // S00: noi voi VIP master
    .apb_s00_psel_slv_i    (apb_bus.PSEL),
    .apb_s00_paddr_slv_i   (apb_bus.PADDR),
    .apb_s00_pwrite_slv_i  (apb_bus.PWRITE),
    .apb_s00_pwdata_slv_i  (apb_bus.PWDATA),
    .apb_s00_penable_slv_i (apb_bus.PENABLE),
    .apb_s00_pready_slv_o  (s00_pready),
    .apb_s00_pslverr_slv_o (s00_pslverr),
    .apb_s00_prdata_slv_o  (s00_prdata),

    // S01: noi voi VIP master thu hai
    .apb_s01_psel_slv_i    (s01_bus.PSEL),
    .apb_s01_paddr_slv_i   (s01_bus.PADDR),
    .apb_s01_pwrite_slv_i  (s01_bus.PWRITE),
    .apb_s01_pwdata_slv_i  (s01_bus.PWDATA),
    .apb_s01_penable_slv_i (s01_bus.PENABLE),
    .apb_s01_pready_slv_o  (s01_pready),
    .apb_s01_pslverr_slv_o (s01_pslverr),
    .apb_s01_prdata_slv_o  (s01_prdata),

    // M00: bank bo nho 0 phia sau
    .apb_m00_psel_mstr_o    (m00_psel),
    .apb_m00_paddr_mstr_o   (m00_paddr),
    .apb_m00_pwrite_mstr_o  (m00_pwrite),
    .apb_m00_pwdata_mstr_o  (m00_pwdata),
    .apb_m00_penable_mstr_o (m00_penable),
    .apb_m00_pready_mstr_i  (m00_pready),
    .apb_m00_pslverr_mstr_i (m00_pslverr),
    .apb_m00_prdata_mstr_i  (m00_prdata),

    // M01: bank bo nho 1 phia sau
    .apb_m01_psel_mstr_o    (m01_psel),
    .apb_m01_paddr_mstr_o   (m01_paddr),
    .apb_m01_pwrite_mstr_o  (m01_pwrite),
    .apb_m01_pwdata_mstr_o  (m01_pwdata),
    .apb_m01_penable_mstr_o (m01_penable),
    .apb_m01_pready_mstr_i  (m01_pready),
    .apb_m01_pslverr_mstr_i (m01_pslverr),
    .apb_m01_prdata_mstr_i  (m01_prdata)
  );

  // UVM config_db + run_test
  initial begin
    // bo nho sau M00 / M01: VIP slave 1 va 2 (ACTIVE)
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_slave_if_1", m00_bus);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_slave_if_2", m01_bus);
    // bus cua master thu hai (S01)
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_if_1", s01_bus);
  end

  // Interconnect phat PENABLE toi moi cong slave; PSELx chon mot cong.
  // Cong khong duoc chon thay PENABLE=1 khi PSEL=0 la hop le.
  initial begin
    m00_bus.sva_penable_needs_psel = 1'b0;
    m01_bus.sva_penable_needs_psel = 1'b0;
  end

endmodule : tb_top
