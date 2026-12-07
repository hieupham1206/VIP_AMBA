`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

import axi_pkg::*;
`include "axi_tb_harness.sv"
import apb_pkg::*;

module tb_top;
  logic clk;
  logic rst_n;

  // clock, reset (20 ns), config_db "vif", run_test va timeout: axi_tb_harness

  // Cac interface
  axi_if #(
    .AXI_ID_WIDTH(8),   // mac dinh cua interface (kieu virtual interface cua VIP); DUT dung 4 bit
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32),
    .AXI_PROT_WIDTH(3),
    .AXI_USER_WIDTH(1)
  ) axi_vif(.aclk(clk), .aresetn(rst_n));
  axi_tb_harness #(.RESET_NS(20)) harness (.aclk(clk), .aresetn(rst_n), .bus(axi_vif));

  apb_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) apb_vif(.PCLK(clk), .PRESETn(rst_n));

  logic [3:0] apb_psel;

  // Tao instance DUT axi_apb_bridge_0 cua Vivado
  axi_apb_bridge_0 u_dut (
    // Interface AXI4-Lite slave
    .s_axi_aclk    (clk),
    .s_axi_aresetn (rst_n),
    
    .s_axi_awaddr  (axi_vif.awaddr),
    .s_axi_awvalid (axi_vif.awvalid),
    .s_axi_awready (axi_vif.awready),
    
    .s_axi_wdata   (axi_vif.wdata),
    .s_axi_wvalid  (axi_vif.wvalid),
    .s_axi_wready  (axi_vif.wready),
    
    .s_axi_bresp   (axi_vif.bresp),
    .s_axi_bvalid  (axi_vif.bvalid),
    .s_axi_bready  (axi_vif.bready),
    
    .s_axi_araddr  (axi_vif.araddr),
    .s_axi_arvalid (axi_vif.arvalid),
    .s_axi_arready (axi_vif.arready),
    
    .s_axi_rdata   (axi_vif.rdata),
    .s_axi_rresp   (axi_vif.rresp),
    .s_axi_rvalid  (axi_vif.rvalid),
    .s_axi_rready  (axi_vif.rready),

    // Interface APB master
    .m_apb_paddr   (apb_vif.PADDR),
    .m_apb_penable (apb_vif.PENABLE),
    .m_apb_pwrite  (apb_vif.PWRITE),
    .m_apb_pwdata  (apb_vif.PWDATA),
    .m_apb_psel    (apb_psel),
    .m_apb_prdata  (apb_vif.PRDATA),
    .m_apb_pready  ({3'b000, apb_vif.PREADY}),
    .m_apb_pslverr ({3'b000, apb_vif.PSLVERR}),

    // IP duoc sinh voi 4 cong APB slave; test chi dung slave 1
    .m_apb_prdata2 (32'h0),
    .m_apb_prdata3 (32'h0),
    .m_apb_prdata4 (32'h0)
  );

  assign apb_vif.PSEL = apb_psel[0];

  // test chi truy cap slave 1: neu slave khac duoc chon tuc la address map sai
  a_unused_psel: assert property (@(posedge clk) disable iff (!rst_n) apb_psel[3:1] == 3'b000)
    else `uvm_error("TB_PSEL", $sformatf("PSEL of an unused APB slave asserted (psel=%b)", apb_psel))

  // Noi co dinh cac tin hieu AXI ma IP Vivado de ho
  assign axi_vif.bid = 0;
  assign axi_vif.rid = 0;
  assign axi_vif.rlast = 1;
  assign axi_vif.buser = 0;
  assign axi_vif.ruser = 0;

  // Bus APB phia sau bridge (environment APB cua test)
  // PENABLE dung chung cho 4 APB slave cua bridge: tren bus cua slave 1
  // no van co xung khi slave khac (hoac khong slave nao) dang duoc truy cap
  initial begin
    apb_vif.sva_penable_needs_psel = 1'b0;
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
  end

endmodule

`include "vivado_axi_tests.sv"
`include "vivado_ip_tests.sv"
