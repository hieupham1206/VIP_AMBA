// Clock, reset va run_test() dung chung cho cac testbench AHB.

`ifndef AHB_TB_HARNESS_SV
`define AHB_TB_HARNESS_SV

module ahb_tb_harness #(
  parameter int     CLK_PERIOD   = 10,                        // ns
  parameter int     RESET_CYCLES = 5,                         // xung +VIP_RESET_AT
  parameter int     RESET_NS     = CLK_PERIOD * RESET_CYCLES, // do dai reset ban dau
  parameter longint TIMEOUT_NS   = 1_000_000
)(
  output logic hclk,
  output logic hresetn,
  ahb_if       bus
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  initial begin
    hclk = 0;
    forever #(CLK_PERIOD / 2.0 * 1ns) hclk = ~hclk;
  end

  initial begin
    hresetn = 0;
    #(RESET_NS * 1ns);
    hresetn = 1;
  end

  // reset bus giua chung mo phong: bat giua hai canh len,
  // giu trong RESET_CYCLES chu ky
  initial begin
    int unsigned t;
    if ($value$plusargs("VIP_RESET_AT=%d", t)) begin
      #(t * 1ns);
      @(negedge hclk) hresetn = 0;
      repeat (RESET_CYCLES) @(negedge hclk);
      hresetn = 1;
    end
  end

  initial begin
    uvm_config_db#(virtual ahb_if)::set(null, "*", "vif", bus);
    run_test();
  end

  initial begin
    #(TIMEOUT_NS * 1ns);
    `uvm_fatal("TIMEOUT", $sformatf("Simulation timed out after %0d ns", TIMEOUT_NS))
  end

endmodule : ahb_tb_harness

`endif // AHB_TB_HARNESS_SV
