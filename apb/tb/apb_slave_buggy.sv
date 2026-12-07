`timescale 1ns/1ps
// Slave APB co cai san loi, dung cho apb_buggy_slave_test.
//   #1 PRDATA XOR 0xDEADBEEF o 0x10-0x1F       #4 bo qua PSTRB khi ghi
//   #2 PSLVERR khi ghi vao 0x30-0x3F           #5 PRDATA = X o 0x50
//   #3 hai wait state o 0x20 (hop le, truong   #6 PSLVERR = X o 0x60
//      hop doi chung: khong duoc bao loi)

module apb_slave_buggy #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32,
  parameter int MEM_DEPTH  = 256    // so word
)(
  input  logic                      PCLK,
  input  logic                      PRESETn,
  input  logic [ADDR_WIDTH-1:0]     PADDR,
  input  logic                      PSEL,
  input  logic                      PENABLE,
  input  logic                      PWRITE,
  input  logic [DATA_WIDTH-1:0]     PWDATA,
  input  logic [DATA_WIDTH/8-1:0]   PSTRB,
  output logic [DATA_WIDTH-1:0]     PRDATA,
  output logic                      PREADY,
  output logic                      PSLVERR
);

  localparam int STRB_WIDTH = DATA_WIDTH / 8;
  localparam int ADDR_LSB   = $clog2(STRB_WIDTH);

  // Mang bo nho
  logic [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

  // Dia chi word
  logic [$clog2(MEM_DEPTH)-1:0] word_addr;
  assign word_addr = PADDR[ADDR_LSB +: $clog2(MEM_DEPTH)];

  // #3: PREADY thap hai chu ky sau SETUP o 0x20, con lai thi cao
  logic [1:0] wait_cnt;
  logic       pready_reg;
  logic       in_wait_state;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      wait_cnt     <= 2'd0;
      pready_reg   <= 1'b1;
      in_wait_state <= 1'b0;
    end else begin
      if (PSEL && !PENABLE && (PADDR[7:0] == 8'h20)) begin
        wait_cnt     <= 2'd2;
        pready_reg   <= 1'b0;
        in_wait_state <= 1'b1;
      end else if (in_wait_state) begin
        if (wait_cnt > 0) begin
          wait_cnt   <= wait_cnt - 1;
          pready_reg <= 1'b0;
        end else begin
          pready_reg   <= 1'b1;
          in_wait_state <= 1'b0;
        end
      end else begin
        pready_reg <= 1'b1;
      end
    end
  end

  assign PREADY = pready_reg;

  // #2 va #6: PSLVERR o chu ky ket thuc cua lenh ghi
  logic slverr_reg;

  always_comb begin
    slverr_reg = 1'b0;
    if (PSEL && PENABLE && PWRITE && PREADY) begin
      if (PADDR[7:0] >= 8'h30 && PADDR[7:0] <= 8'h3F) begin
        slverr_reg = 1'b1;
      end else if (PADDR[7:0] == 8'h60) begin
        slverr_reg = 1'bx;
      end
    end
  end

  assign PSLVERR = slverr_reg;

  // Ghi: ghi ca word, bat ke PSTRB (#4)
  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      for (int i = 0; i < MEM_DEPTH; i++)
        mem[i] <= '0;
    end else begin
      if (PSEL && PENABLE && PWRITE && PREADY) begin
        mem[word_addr] <= PWDATA;
      end
    end
  end

  // Doc (#1, #5)
  always_comb begin
    if (PSEL && !PWRITE) begin
      if (PADDR[7:0] >= 8'h10 && PADDR[7:0] <= 8'h1F) begin
        PRDATA = mem[word_addr] ^ 32'hDEAD_BEEF;
      end else if (PADDR[7:0] == 8'h50) begin
        PRDATA = 'x;
      end else begin
        PRDATA = mem[word_addr];
      end
    end else begin
      PRDATA = '0;
    end
  end

endmodule : apb_slave_buggy
