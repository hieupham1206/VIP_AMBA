`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

// Package VIP
import ahb_pkg::*;
`include "ahb_tb_harness.sv"

// Dinh nghia cac test
`include "ahb_base_test.sv"
`include "ahb_buggy_slave_test.sv"
`include "ahb_wrap_1kb_test.sv"
`include "ahb_sanity_test.sv"
`include "ahb_active_slave_test.sv"
`include "ahb_err_inj_test.sv"
`include "ahb_extra_tests.sv"
`include "ahb_feature_tests.sv"
`include "ahb_generic_tests.sv"

module tb_top;

  logic HCLK;
  logic HRESETn;

  // Interface; ahb_tb_harness tao clock va reset (+VIP_RESET_AT=<ns>:
  // reset bus giua test), dang ky interface va goi UVM test
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(20)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Chon DUT
  //   mac dinh         : ahb_slave_mem   (bo nho AHB chuan; dia chi
  //                      0xF080-0xF0FF tra ERROR 2 chu ky)
  //   +AHB_DUT=BUGGY hoac cac test loi mong doi ahb_single_rw_test /
  //   ahb_buggy_slave_test : ahb_slave_buggy (3 loi cai san)
  //   che do VIP-VIP   : khong co RTL nao lai bus (ahb_active_slave_test,
  //                      ahb_err_inj_test, hoac +VIP_SLAVE_ACTIVE)
  bit enable_rtl_dut = 1;
  bit use_buggy      = 0;

  initial begin
    string test_name, dut_sel;
    if ($value$plusargs("UVM_TESTNAME=%s", test_name)) begin
      if (test_name == "ahb_active_slave_test" ||
          test_name == "ahb_err_inj_test" || test_name == "ahb_active_slave_wait_test" ||
          test_name == "ahb_cb_err_inj_test" || test_name == "ahb_ral_test" || test_name == "ahb_reset_test" || test_name == "ahb_slave_seq_test" ||
          test_name == "ahb_locked_test" || test_name == "ahb_slave_cb_err_inj_test" ||
          test_name == "ahb_perf_check_test") begin
        enable_rtl_dut = 0;
        `uvm_info("TB_TOP", $sformatf("RTL DUT DISABLED for test: %s", test_name), UVM_LOW)
      end
      if (test_name == "ahb_single_rw_test" || test_name == "ahb_buggy_slave_test")
        use_buggy = 1;
    end
    if ($test$plusargs("VIP_SLAVE_ACTIVE")) begin
      enable_rtl_dut = 0;
      `uvm_info("TB_TOP", "RTL DUT DISABLED via +VIP_SLAVE_ACTIVE", UVM_LOW)
    end
    if ($value$plusargs("AHB_DUT=%s", dut_sel) && (dut_sel == "BUGGY" || dut_sel == "buggy"))
      use_buggy = 1;
    if (enable_rtl_dut)
      `uvm_info("TB_TOP", $sformatf("AHB DUT = %s", use_buggy ? "ahb_slave_buggy (injected bugs)" : "ahb_slave_mem (golden)"), UVM_LOW)
  end

  wire [31:0] g_hrdata, b_hrdata;
  wire        g_hreadyout, b_hreadyout;
  wire        g_hresp, b_hresp;

  // Noi co dieu kien: output cua DUT duoc chon -> bus cua interface
  assign vif.HRDATA = !enable_rtl_dut ? 32'bz : (use_buggy ? b_hrdata    : g_hrdata);
  assign vif.HREADY = !enable_rtl_dut ? 1'bz  : (use_buggy ? b_hreadyout : g_hreadyout);
  assign vif.HRESP  = !enable_rtl_dut ? 1'bz  : (use_buggy ? b_hresp     : g_hresp);

  // Slave AHB chuan
  ahb_slave_mem #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32),
    .ERR_BASE  (32'h0000_F080),
    .ERR_SIZE  (128)
  ) dut_golden (
    .HCLK      (HCLK),
    .HRESETn   (HRESETn),
    .HSEL      (enable_rtl_dut && !use_buggy),
    .HADDR     (vif.HADDR),
    .HTRANS    (vif.HTRANS),
    .HWRITE    (vif.HWRITE),
    .HSIZE     (vif.HSIZE),
    .HBURST    (vif.HBURST),
    .HPROT     (vif.HPROT),
    .HMASTLOCK (vif.HMASTLOCK),
    .HREADY    (vif.HREADY),
    .HWDATA    (vif.HWDATA),
    .HRDATA    (g_hrdata),
    .HREADYOUT (g_hreadyout),
    .HRESP     (g_hresp)
  );

  // Slave RTL co loi (loi cai san)
  ahb_slave_buggy #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) dut (
    .HCLK      (HCLK),
    .HRESETn   (HRESETn),
    .HADDR     (vif.HADDR),
    .HTRANS    (vif.HTRANS),
    .HWRITE    (vif.HWRITE),
    .HSIZE     (vif.HSIZE),
    .HBURST    (vif.HBURST),
    .HPROT     (vif.HPROT),
    .HMASTLOCK (vif.HMASTLOCK),
    .HWDATA    (vif.HWDATA),
    .HSEL      (enable_rtl_dut && use_buggy),
    .HRDATA    (b_hrdata),
    .HREADYOUT (b_hreadyout),
    .HRESP     (b_hresp)
  );

  // Dump wave de debug: +DUMP
  initial
    if ($test$plusargs("DUMP")) begin
      $dumpfile("dump.vcd");
      $dumpvars(0, tb_top);
    end

endmodule
