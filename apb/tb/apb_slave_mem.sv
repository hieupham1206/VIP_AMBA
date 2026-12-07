// Slave bo nho APB dung cho testbench rieng cua VIP APB.

`ifndef APB_SLAVE_MEM_SV
`define APB_SLAVE_MEM_SV

module apb_slave_mem #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32,
  parameter int MEM_DEPTH  = 1024   // so word
)(
  input  logic                   PCLK,
  input  logic                   PRESETn,
  input  logic [ADDR_WIDTH-1:0]  PADDR,
  input  logic                   PSEL,
  input  logic                   PENABLE,
  input  logic                   PWRITE,
  input  logic [DATA_WIDTH-1:0]  PWDATA,
  input  logic [DATA_WIDTH/8-1:0] PSTRB,
  output logic [DATA_WIDTH-1:0]  PRDATA,
  output logic                   PREADY,
  output logic                   PSLVERR
);

  localparam int STRB_WIDTH = DATA_WIDTH / 8;
  localparam int ADDR_LSB   = $clog2(STRB_WIDTH);

  // Mang bo nho
  logic [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

  // Dia chi word
  logic [$clog2(MEM_DEPTH)-1:0] word_addr;
  assign word_addr = PADDR[ADDR_LSB +: $clog2(MEM_DEPTH)];

  // Luon ready (khong wait state)
  assign PREADY  = 1'b1;
  assign PSLVERR = 1'b0;

  // Logic ghi
  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      for (int i = 0; i < MEM_DEPTH; i++) begin
        mem[i] <= '0;
      end
    end else begin
      if (PSEL && PENABLE && PWRITE && PREADY) begin
        for (int i = 0; i < STRB_WIDTH; i++) begin
          if (PSTRB[i])
            mem[word_addr][i*8 +: 8] <= PWDATA[i*8 +: 8];
        end
      end
    end
  end

  // Logic doc
  always_comb begin
    if (PSEL && !PWRITE)
      PRDATA = mem[word_addr];
    else
      PRDATA = '0;
  end

endmodule : apb_slave_mem

`endif // APB_SLAVE_MEM_SV
