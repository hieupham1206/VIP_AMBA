// Top cua testbench rieng cho VIP APB.

`timescale 1ns/1ps

`include "apb_if.sv"
`include "apb_tb_harness.sv"

// Include thu vien test BEN NGOAI module (trong scope $unit)
// de tranh loi import hai lan voi QuestaSim ban cu
package apb_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_test_lib.sv"
endpackage : apb_test_pkg

module tb_top;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_test_pkg::*;

  // Tham so
  parameter int ADDR_WIDTH   = 32;
  parameter int DATA_WIDTH   = 32;
  parameter int CLK_PERIOD   = 10;  // ns
  parameter int MEM_DEPTH    = 256;

  // Clock, reset, interface; apb_tb_harness tao clock va reset
  // (+VIP_RESET_AT=<ns>: reset bus giua test), dang ky interface
  // va goi UVM test
  logic PCLK;
  logic PRESETn;

  apb_if apb_if_0 (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );

  apb_tb_harness #(.CLK_PERIOD(CLK_PERIOD)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_if_0));

  // Chon DUT
  //   mac dinh         : apb_slave_mem   (bo nho APB4 chuan, DUT tham chieu)
  //   +APB_DUT=BUGGY   : apb_slave_buggy (6 loi cai san)
  //   che do VIP-VIP   : khong co RTL nao lai bus (apb_active_slave_test,
  //                      cac test apb_vip_*, hoac +VIP_SLAVE_ACTIVE)
  bit enable_rtl_dut = 1;
  bit use_buggy      = 0;
  string testname;
  string dut_sel;
  initial begin
    if ($value$plusargs("UVM_TESTNAME=%s", testname)) begin
      if (testname == "apb_active_slave_test" ||
          (testname.len() >= 7 && testname.substr(0, 6) == "apb_vip"))
        enable_rtl_dut = 0;
    end
    if ($test$plusargs("VIP_SLAVE_ACTIVE")) enable_rtl_dut = 0;
    if (testname == "apb_buggy_slave_test") use_buggy = 1; // test nay luon chay tren DUT co loi
    if ($value$plusargs("APB_DUT=%s", dut_sel) && (dut_sel == "BUGGY" || dut_sel == "buggy"))
      use_buggy = 1;

    if (enable_rtl_dut == 0)
      $display("[TB_TOP] VIP Active Slave Mode: RTL DUT DISABLED (enable_rtl_dut=0)");
    else
      $display("[TB_TOP] RTL DUT Mode: %s", use_buggy ? "apb_slave_buggy (injected bugs)" : "apb_slave_mem (golden)");
  end

  wire [DATA_WIDTH-1:0] g_prdata, b_prdata;
  wire                  g_pready, b_pready;
  wire                  g_pslverr, b_pslverr;

  wire g_psel = (enable_rtl_dut && !use_buggy) ? apb_if_0.PSEL : 1'b0;
  wire b_psel = (enable_rtl_dut &&  use_buggy) ? apb_if_0.PSEL : 1'b0;

  // DUT chuan
  apb_slave_mem #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(DATA_WIDTH),
    .MEM_DEPTH (1024)
  ) dut_golden (
    .PCLK    (PCLK),
    .PRESETn (PRESETn),
    .PADDR   (apb_if_0.PADDR),
    .PSEL    (g_psel),
    .PENABLE (apb_if_0.PENABLE),
    .PWRITE  (apb_if_0.PWRITE),
    .PWDATA  (apb_if_0.PWDATA),
    .PSTRB   (apb_if_0.PSTRB),
    .PRDATA  (g_prdata),
    .PREADY  (g_pready),
    .PSLVERR (g_pslverr)
  );

  // DUT co loi (loi cai san)
  apb_slave_buggy #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(DATA_WIDTH),
    .MEM_DEPTH(MEM_DEPTH)
  ) dut (
    .PCLK    (PCLK),
    .PRESETn (PRESETn),
    .PADDR   (apb_if_0.PADDR),
    .PSEL    (b_psel),
    .PENABLE (apb_if_0.PENABLE),
    .PWRITE  (apb_if_0.PWRITE),
    .PWDATA  (apb_if_0.PWDATA),
    .PSTRB   (apb_if_0.PSTRB),
    .PRDATA  (b_prdata),
    .PREADY  (b_pready),
    .PSLVERR (b_pslverr)
  );

  assign apb_if_0.PRDATA  = !enable_rtl_dut ? 'z : (use_buggy ? b_prdata  : g_prdata);
  assign apb_if_0.PREADY  = !enable_rtl_dut ? 'z : (use_buggy ? b_pready  : g_pready);
  assign apb_if_0.PSLVERR = !enable_rtl_dut ? 'z : (use_buggy ? b_pslverr : g_pslverr);

endmodule : tb_top
