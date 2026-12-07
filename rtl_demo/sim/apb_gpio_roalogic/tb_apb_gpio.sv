// Testbench cho apb_gpio cua Roa Logic.

`timescale 1ns/1ps

`include "apb_if.sv"
`include "apb_tb_harness.sv"

package apb_gpio_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_base_test.sv"
  `include "apb_gpio_tests.sv"
endpackage : apb_gpio_test_pkg

module tb_apb_gpio;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_gpio_test_pkg::*;

  parameter int ADDR_WIDTH = 32;
  parameter int DATA_WIDTH = 32;
  parameter int STRB_WIDTH = DATA_WIDTH / 8;
  parameter int CLK_PERIOD = 10;

  logic PCLK;
  logic PRESETn;

  // Interface APB4; harness tao clock va reset, dang ky
  // interface va goi UVM test
  apb_if apb_bus (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );

  apb_tb_harness #(.CLK_PERIOD(CLK_PERIOD)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_bus));

  // Tin hieu GPIO
  wire [DATA_WIDTH-1:0] gpio_i;
  wire [DATA_WIDTH-1:0] gpio_o;
  wire [DATA_WIDTH-1:0] gpio_oe;
  wire                  irq_o;

  // Noi vong output ve input de kiem tra
  assign gpio_i = gpio_o;

  // Tao instance DUT APB GPIO ma nguon mo cua Roa Logic
  apb_gpio #(
    .PDATA_SIZE(DATA_WIDTH)
  ) u_apb_gpio (
    .PCLK    (PCLK),
    .PRESETn (PRESETn),
    .PSEL    (apb_bus.PSEL),
    .PENABLE (apb_bus.PENABLE),
    .PADDR   (apb_bus.PADDR[5:2]),
    .PWRITE  (apb_bus.PWRITE),
    .PSTRB   (apb_bus.PSTRB),
    .PWDATA  (apb_bus.PWDATA),
    .PRDATA  (apb_bus.PRDATA),
    .PREADY  (apb_bus.PREADY),
    .PSLVERR (apb_bus.PSLVERR),
    .irq_o   (irq_o),
    .gpio_i  (gpio_i),
    .gpio_o  (gpio_o),
    .gpio_oe (gpio_oe)
  );

endmodule
