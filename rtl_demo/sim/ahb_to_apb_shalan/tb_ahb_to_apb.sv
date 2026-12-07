// Testbench cho AHB_APB_BRIDGE cua M. Shalan, phia sau la apb_gpio.

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

// Cac package VIP
`include "apb_if.sv"
import ahb_pkg::*;
`include "ahb_tb_harness.sv"
import apb_pkg::*;

`include "ahb_base_test.sv"
`include "ahb_to_apb_tests.sv"

module tb_ahb_to_apb;

  logic HCLK;
  logic HRESETn;

  // clock, reset, config_db va run_test: ahb_tb_harness
  // Tao instance interface AHB-Lite
  ahb_if vif(HCLK, HRESETn);
  ahb_tb_harness #(.RESET_NS(20)) harness (.hclk(HCLK), .hresetn(HRESETn), .bus(vif));

  // Day cho cong AHB slave cua bridge
  wire        bridge_hreadyout;
  wire [31:0] bridge_hrdata;

  assign vif.HRDATA = bridge_hrdata;
  assign vif.HREADY = bridge_hreadyout;
  assign vif.HRESP  = 1'b0;

  // Day bus APB giua bridge va APB GPIO
  wire        apb_pclk;
  wire        apb_presetn;
  wire        apb_psel;
  wire [31:0] apb_prdata;
  wire        apb_pready;
  wire [31:0] apb_pwdata;
  wire        apb_penable;
  wire [31:0] apb_paddr;
  wire        apb_pwrite;

  // Tao instance AHB_APB_BRIDGE cua Mohamed Shalan
  AHB_APB_BRIDGE #(
    .SLOW_PCLK(0)
  ) u_ahb_apb_bridge (
    .HCLK      (HCLK),
    .HRESETn   (HRESETn),

    // Interface AHB slave
    .HSEL      (1'b1),
    .HADDR     (vif.master_cb.HADDR),
    .HTRANS    (vif.master_cb.HTRANS),
    .HWRITE    (vif.master_cb.HWRITE),
    .HREADY    (bridge_hreadyout),
    .HWDATA    (vif.master_cb.HWDATA),
    .HSIZE     (vif.master_cb.HSIZE),
    .HREADYOUT (bridge_hreadyout),
    .HRDATA    (bridge_hrdata),

    // Interface APB master
    .PCLK      (apb_pclk),
    .PRESETn   (apb_presetn),
    .PSEL      (apb_psel),
    .PRDATA    (apb_prdata),
    .PREADY    (apb_pready),
    .PWDATA    (apb_pwdata),
    .PENABLE   (apb_penable),
    .PADDR     (apb_paddr),
    .PWRITE    (apb_pwrite)
  );

  // Tin hieu GPIO
  wire [31:0] gpio_i;
  wire [31:0] gpio_o;
  wire [31:0] gpio_oe;
  wire        irq_o;

  // Noi vong output ve input de kiem tra
  assign gpio_i = gpio_o;

  // Slave APB = GPIO nam sau mot wrapper chen wait state (config_db, test dat):
  //   apb_max_wait : moi transfer co 0..apb_max_wait wait state (0 = khong co)
  //   apb_ready_idle : PREADY ngoai ACCESS phase (IHI 0024C chi dinh nghia
  //                    PREADY trong ACCESS): 0 = thap khi dang co wait cho,
  //                    1 = cao (mac dinh slave san sang)
  // So wait state cua transfer tiep theo duoc boc khi mot transfer
  // xong (transfer dau tien thi khong co); GPIO chi thay PENABLE o chu ky
  // ACCESS cuoi, nen moi transfer no chi thuc hien mot lan.
  int unsigned apb_max_wait = 0;
  bit          apb_ready_idle = 0;
  int unsigned apb_wait_cnt;
  wire         gpio_pready, gpio_pslverr;
  initial begin
    #1;
    void'(uvm_config_db#(int unsigned)::get(null, "", "apb_max_wait", apb_max_wait));
    void'(uvm_config_db#(bit)::get(null, "", "apb_ready_idle", apb_ready_idle));
  end
  always @(posedge HCLK or negedge HRESETn)
    if (!HRESETn)
      apb_wait_cnt <= 0;
    else if (apb_psel && apb_penable && apb_pready)
      apb_wait_cnt <= apb_max_wait ? $urandom_range(0, apb_max_wait) : 0;
    else if (apb_psel && apb_penable)
      apb_wait_cnt <= apb_wait_cnt - 1;
  assign apb_pready = gpio_pready && (apb_wait_cnt == 0 || apb_ready_idle && !apb_penable);

  // Bus APB ma environment APB passive thay (bridge APB3: khong co PSTRB / PPROT)
  apb_if apb_bus(apb_pclk, apb_presetn);
  assign apb_bus.PSEL    = apb_psel;
  assign apb_bus.PENABLE = apb_penable;
  assign apb_bus.PADDR   = apb_paddr;
  assign apb_bus.PWRITE  = apb_pwrite;
  assign apb_bus.PWDATA  = apb_pwdata;
  assign apb_bus.PSTRB   = 4'hF;
  assign apb_bus.PPROT   = 3'h0;
  assign apb_bus.PRDATA  = apb_prdata;
  assign apb_bus.PREADY  = apb_pready;
  assign apb_bus.PSLVERR = gpio_pslverr;
  initial uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif_bridge", apb_bus);

  // Tao instance DUT APB GPIO cua Roa Logic
  apb_gpio #(
    .PDATA_SIZE(32)
  ) u_apb_gpio (
    .PCLK    (apb_pclk),
    .PRESETn (apb_presetn),
    .PSEL    (apb_psel),
    .PENABLE (apb_penable && apb_wait_cnt == 0),
    .PADDR   (apb_paddr[5:2]),
    .PWRITE  (apb_pwrite),
    .PSTRB   (4'b1111),
    .PWDATA  (apb_pwdata),
    .PRDATA  (apb_prdata),
    .PREADY  (gpio_pready),
    .PSLVERR (gpio_pslverr),
    .gpio_i  (gpio_i),
    .gpio_o  (gpio_o),
    .gpio_oe (gpio_oe),
    .irq_o   (irq_o)
  );

endmodule : tb_ahb_to_apb
