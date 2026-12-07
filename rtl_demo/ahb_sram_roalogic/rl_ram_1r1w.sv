//-------------------------------------------------------------
// File    : rl_ram_1r1w.sv
// Author  : Roa Logic Memory Primitive / AMBA Demo
// Description : Generic 1 Read / 1 Write Dual Port RAM
//               with byte enables and asynchronous memory read
//-------------------------------------------------------------

`timescale 1ns/1ps

module rl_ram_1r1w #(
  parameter int ABITS      = 10,
  parameter int DBITS      = 32,
  parameter     TECHNOLOGY = "GENERIC",
  parameter     INIT_FILE  = ""
)(
  input  wire             rst_ni,
  input  wire             clk_i,

  // Write port
  input  wire [ABITS-1:0]   waddr_i,
  input  wire               we_i,
  input  wire [DBITS/8-1:0] be_i,
  input  wire [DBITS-1:0]   din_i,

  // Read port
  input  wire             re_i,
  input  wire [ABITS-1:0] raddr_i,
  output wire [DBITS-1:0] dout_o
);

  localparam int DEPTH = 1 << ABITS;

  // Memory array
  reg [DBITS-1:0] mem [0:DEPTH-1];

  // Synchronous Write with Byte Enables
  always @(posedge clk_i) begin
    if (we_i) begin
      for (int b = 0; b < DBITS/8; b++) begin
        if (be_i[b]) begin
          mem[waddr_i][b*8 +: 8] <= din_i[b*8 +: 8];
        end
      end
    end
  end

  // Synchronous Read (Standard SRAM synchronous memory core)
  reg [DBITS-1:0] dout_r;

  always @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      dout_r <= {DBITS{1'b0}};
    end else if (re_i) begin
      dout_r <= mem[raddr_i];
    end
  end

  assign dout_o = dout_r;

endmodule

