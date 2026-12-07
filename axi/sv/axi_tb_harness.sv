// Clock, reset va run_test() dung chung cho cac testbench AXI.

`ifndef AXI_TB_HARNESS_SV
`define AXI_TB_HARNESS_SV

module axi_tb_harness #(
  parameter int     CLK_PERIOD   = 10,                        // ns
  parameter int     RESET_CYCLES = 5,                         // xung +VIP_RESET_AT
  parameter int     RESET_NS     = CLK_PERIOD * RESET_CYCLES, // do dai reset ban dau
  parameter longint TIMEOUT_NS   = 5_000_000
)(
  output logic aclk,
  output logic aresetn,
  axi_if       bus
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  initial begin
    aclk = 0;
    forever #(CLK_PERIOD / 2.0 * 1ns) aclk = ~aclk;
  end

  initial begin
    aresetn = 0;
    #(RESET_NS * 1ns);
    aresetn = 1;
  end

  // reset bus giua chung mo phong: bat giua hai canh len,
  // giu trong RESET_CYCLES chu ky
  initial begin
    int unsigned t;
    if ($value$plusargs("VIP_RESET_AT=%d", t)) begin
      #(t * 1ns);
      @(negedge aclk) aresetn = 0;
      repeat (RESET_CYCLES) @(negedge aclk);
      aresetn = 1;
    end
  end

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "vif", bus);
    run_test();
  end

  initial begin
    #(TIMEOUT_NS * 1ns);
    `uvm_fatal("TIMEOUT", $sformatf("Simulation timed out after %0d ns", TIMEOUT_NS))
  end

endmodule : axi_tb_harness

`endif // AXI_TB_HARNESS_SV
