// Testbench cho bridge axil2apb cua ZipCPU, phia sau la apb_gpio.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import axi_pkg::*;
import ahb_pkg::*;
import apb_pkg::*;
import amba_pkg::*;
`include "axi_tb_harness.sv"

`include "axi_to_apb_tests.sv"

module tb_axi_to_apb;

  logic aclk;
  logic aresetn;

  // clock, reset (30 ns), config_db "vif" va run_test: axi_tb_harness

  // Interface AXI4 (VIP master lai o che do AXI-Lite)
  axi_if vif(aclk, aresetn);
  axi_tb_harness #(.RESET_NS(30)) harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  // Tin hieu noi sang APB
  wire        psel;
  wire        penable;
  wire        pready;
  wire [31:0] paddr;
  wire        pwrite;
  wire [31:0] pwdata;
  wire [3:0]  pwstrb;
  wire [2:0]  pprot;
  wire [31:0] prdata;
  wire        pslverr;

  // Theo doi ID AXI de dinh tuyen response trong bridge AXI-Lite
  reg [3:0] bid_reg, rid_reg;
  always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
      bid_reg <= '0;
      rid_reg <= '0;
    end else begin
      if (vif.awvalid && vif.awready) bid_reg <= vif.awid;
      if (vif.arvalid && vif.arready) rid_reg <= vif.arid;
    end
  end
  assign vif.bid = bid_reg;
  assign vif.rid = rid_reg;
  assign vif.rlast = 1'b1;

  // Tao instance bridge axil2apb cua Dan Gisselquist (ZipCPU)
  axil2apb #(
    .C_AXI_ADDR_WIDTH(32),
    .C_AXI_DATA_WIDTH(32),
    .OPT_OUTGOING_SKIDBUFFER(1'b0)
  ) u_axil2apb (
    .S_AXI_ACLK    (aclk),
    .S_AXI_ARESETN (aresetn),

    // Dia chi ghi
    .S_AXI_AWVALID (vif.awvalid),
    .S_AXI_AWREADY (vif.awready),
    .S_AXI_AWADDR  (vif.awaddr),
    .S_AXI_AWPROT  (vif.awprot),

    // Du lieu ghi
    .S_AXI_WVALID  (vif.wvalid),
    .S_AXI_WREADY  (vif.wready),
    .S_AXI_WDATA   (vif.wdata),
    .S_AXI_WSTRB   (vif.wstrb),

    // Response ghi
    .S_AXI_BVALID  (vif.bvalid),
    .S_AXI_BREADY  (vif.bready),
    .S_AXI_BRESP   (vif.bresp),

    // Dia chi doc
    .S_AXI_ARVALID (vif.arvalid),
    .S_AXI_ARREADY (vif.arready),
    .S_AXI_ARADDR  (vif.araddr),
    .S_AXI_ARPROT  (vif.arprot),

    // Du lieu doc
    .S_AXI_RVALID  (vif.rvalid),
    .S_AXI_RREADY  (vif.rready),
    .S_AXI_RDATA   (vif.rdata),
    .S_AXI_RRESP   (vif.rresp),

    // Interface APB master
    .M_APB_PSEL    (psel),
    .M_APB_PENABLE (penable),
    .M_APB_PREADY  (pready),
    .M_APB_PADDR   (paddr),
    .M_APB_PWRITE  (pwrite),
    .M_APB_PWDATA  (pwdata),
    .M_APB_PWSTRB  (pwstrb),
    .M_APB_PPROT   (pprot),
    .M_APB_PRDATA  (prdata),
    .M_APB_PSLVERR (pslverr)
  );

  // Noi vong output ve input de kiem tra
  wire [31:0] gpio_i, gpio_o, gpio_oe;
  wire        irq_o;
  assign gpio_i = gpio_o;

  // Tao instance ngoai vi APB GPIO lam slave dich
  apb_gpio #(
    .PDATA_SIZE(32)
  ) u_apb_gpio (
    .PCLK     (aclk),
    .PRESETn  (aresetn),
    .PSEL     (psel),
    .PENABLE  (penable),
    .PADDR    (paddr[5:2]),
    .PWRITE   (pwrite),
    .PSTRB    (pwstrb),
    .PWDATA   (pwdata),
    .PRDATA   (prdata),
    .PREADY   (pready),
    .PSLVERR  (pslverr),
    .irq_o    (irq_o),
    .gpio_i   (gpio_i),
    .gpio_o   (gpio_o),
    .gpio_oe  (gpio_oe)
  );

  // Phia APB cua bridge, do test he thong quan sat (axi_to_apb_sys_test)
  apb_if apb_bus(aclk, aresetn);
  assign apb_bus.PSEL    = psel;
  assign apb_bus.PENABLE = penable;
  assign apb_bus.PADDR   = paddr;
  assign apb_bus.PWRITE  = pwrite;
  assign apb_bus.PWDATA  = pwdata;
  assign apb_bus.PSTRB   = pwstrb;
  assign apb_bus.PPROT   = pprot;
  assign apb_bus.PRDATA  = prdata;
  assign apb_bus.PREADY  = pready;
  assign apb_bus.PSLVERR = pslverr;

  // khong noi: amba_pkg cung chua component AHB, va Questa can mot
  // instance de resolve kieu virtual interface cua chung
  ahb_if ahb_unused(aclk, 1'b1);
  initial ahb_unused.sva_en = 1'b0;

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top*", "axi_vif", vif);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top*", "apb_vif", apb_bus);
  end

endmodule
