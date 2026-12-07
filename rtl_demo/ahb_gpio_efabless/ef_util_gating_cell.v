`timescale 1ns/1ps

module ef_util_gating_cell (
  input  wire clk,
  input  wire clk_en,
  output wire clk_o
);
  assign clk_o = clk & clk_en;
endmodule

module ef_util_sync (
  input  wire clk,
  input  wire in,
  output wire out
);
  reg [1:0] sync_reg = 2'b0;
  always @(posedge clk) sync_reg <= {sync_reg[0], in};
  assign out = sync_reg[1];
endmodule

module ef_util_ped (
  input  wire clk,
  input  wire in,
  output wire out
);
  reg in_d = 1'b0;
  always @(posedge clk) in_d <= in;
  assign out = in && !in_d;
endmodule

module ef_util_ned (
  input  wire clk,
  input  wire in,
  output wire out
);
  reg in_d = 1'b0;
  always @(posedge clk) in_d <= in;
  assign out = !in && in_d;
endmodule
