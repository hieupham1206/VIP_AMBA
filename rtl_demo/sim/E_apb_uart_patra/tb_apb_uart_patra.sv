// Testbench cho slave APB UART cua D. Patra (co loi san).

`timescale 1ns/1ps
`include "apb_tb_harness.sv"

package apb_uart_patra_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;

  `include "apb_base_test.sv"
  `include "apb_uart_patra_tests.sv"
endpackage : apb_uart_patra_test_pkg

module tb_apb_uart_patra;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import apb_pkg::*;
  import apb_uart_patra_test_pkg::*;

  logic PCLK;
  logic PRESETn;

  // Clock 100 MHz, reset (25 ns), config_db va run_test: apb_tb_harness
  apb_if apb_bus(PCLK, PRESETn);
  apb_tb_harness #(.RESET_NS(25)) harness (.pclk(PCLK), .presetn(PRESETn), .bus(apb_bus));

  // Tao instance DUT slave APB cua Divyajyoti Patra
  APB_Slave #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32),
    .MEM_DEPTH(4)
  ) u_slave (
    .PCLK          (apb_bus.PCLK),
    .PResetn       (apb_bus.PRESETn),
    .PADDR         (apb_bus.PADDR),
    .PSELx         (apb_bus.PSEL[0]),
    .PWRITE        (apb_bus.PWRITE),
    .PENABLE       (apb_bus.PENABLE),
    .PWSTRB        (apb_bus.PSTRB),
    .PWDATA        (apb_bus.PWDATA),
    .PRDATA        (apb_bus.PRDATA),
    .PREADY        (apb_bus.PREADY),
    .PSLVERR       (apb_bus.PSLVERR),
    .uart_ctrl_reg (),
    .tx_fifo_data  (),
    .rx_fifo_data  (8'hA5),
    .uart_stat_reg (8'h02),
    .wren_tx       (),
    .rden_rx       ()
  );

endmodule
