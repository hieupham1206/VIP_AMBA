`timescale 1ns/1ps

// Slave bo nho APB don gian
// Tra PREADY va PRDATA cho cac transaction APB
// Co mot mo hinh bo nho nho de luu/tra du lieu

module apb_mem_slave #(
  parameter int MEM_DEPTH = 16384  // 16K word 32 bit = 64KB
)(
  input  wire        clk,
  input  wire        rst_n,
  
  // Cong APB slave
  input  wire [31:0] paddr,
  input  wire        psel,
  input  wire        penable,
  input  wire        pwrite,
  input  wire [31:0] pwdata,
  input  wire [3:0]  pstrb,
  output wire [31:0] prdata,
  output wire        pready,
  output wire        pslverr
);

  // Bo nho trong
  reg [31:0] mem [0:MEM_DEPTH-1];
  
  // Giai ma dia chi (theo word)
  wire [31:0] word_addr = paddr >> 2;
  wire addr_valid = (word_addr < MEM_DEPTH);
  
  // Khoi tao bo nho bang 0
  integer i;
  initial begin
    for (i = 0; i < MEM_DEPTH; i = i + 1)
      mem[i] = 32'h0;
  end

  // PREADY: luon san sang, khong wait state
  assign pready  = (psel && penable) ? 1'b1 : 1'b0;
  
  // PSLVERR: bao loi neu dia chi ngoai vung
  assign pslverr = (psel && penable && !addr_valid) ? 1'b1 : 1'b0;
  
  // PRDATA: du lieu doc tu bo nho
  assign prdata  = (psel && penable && !pwrite && addr_valid) ? mem[word_addr] : 32'h0;

  // Logic ghi - chi ghi khi ACCESS phase xong
  always_ff @(posedge clk) begin
    if (psel && penable && pwrite && pready && addr_valid) begin
      if (pstrb[0]) mem[word_addr][ 7: 0] <= pwdata[ 7: 0];
      if (pstrb[1]) mem[word_addr][15: 8] <= pwdata[15: 8];
      if (pstrb[2]) mem[word_addr][23:16] <= pwdata[23:16];
      if (pstrb[3]) mem[word_addr][31:24] <= pwdata[31:24];
    end
  end

endmodule
