`timescale 1ns/1ps
// Slave memory AHB, dung lam DUT tham chieu cho testbench rieng cua VIP AHB.

module ahb_slave_mem #(
  parameter int ADDR_WIDTH  = 32,
  parameter int DATA_WIDTH  = 32,
  parameter int MEM_BYTES   = 65536,
  parameter int WAIT_STATES = 0,
  parameter logic [31:0] ERR_BASE = 32'hFFFF_F000,
  parameter int          ERR_SIZE = 0              // 0 = khong co vung loi
)(
  input  logic                  HCLK,
  input  logic                  HRESETn,
  input  logic                  HSEL,
  input  logic [ADDR_WIDTH-1:0] HADDR,
  input  logic [1:0]            HTRANS,
  input  logic                  HWRITE,
  input  logic [2:0]            HSIZE,
  input  logic [2:0]            HBURST,
  input  logic [3:0]            HPROT,
  input  logic                  HMASTLOCK,
  input  logic                  HREADY,      // HREADY cua bus (tu interconnect / tu chinh slave nay)
  input  logic [DATA_WIDTH-1:0] HWDATA,
  output logic [DATA_WIDTH-1:0] HRDATA,
  output logic                  HREADYOUT,
  output logic                  HRESP
);

  localparam int STRB = DATA_WIDTH / 8;

  logic [7:0] mem [0:MEM_BYTES-1] = '{default: 8'h00};   // du lieu doc xac dinh truoc lan ghi dau tien

  // Thanh ghi cua data phase
  logic                  dp_valid, dp_write, dp_err;
  logic [ADDR_WIDTH-1:0] dp_addr;
  logic [2:0]            dp_size;
  int unsigned           wait_cnt;
  logic                  err_second;   // chu ky thu hai cua ERROR

  wire stall  = dp_valid && (wait_cnt != 0);
  wire err1   = dp_valid && dp_err && !stall && !err_second;

  assign HREADYOUT = !(stall || err1);
  assign HRESP     = dp_valid && dp_err && !stall;

  function automatic logic in_err_region(logic [ADDR_WIDTH-1:0] a);
    return (ERR_SIZE != 0) && (a >= ERR_BASE) && (a < ERR_BASE + ERR_SIZE);
  endfunction

  // Du lieu doc: ca word cua bus chua dia chi cua data phase
  always_comb begin
    HRDATA = '0;
    if (dp_valid && !dp_write && !dp_err)
      for (int j = 0; j < STRB; j++)
        HRDATA[j*8 +: 8] = mem[((dp_addr & ~(STRB - 1)) + j) % MEM_BYTES];
  end

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      dp_valid   <= 1'b0;
      dp_write   <= 1'b0;
      dp_err     <= 1'b0;
      dp_addr    <= '0;
      dp_size    <= '0;
      wait_cnt   <= 0;
      err_second <= 1'b0;
    end else if (stall) begin
      wait_cnt <= wait_cnt - 1;
    end else if (err1) begin
      err_second <= 1'b1;
    end else begin
      // Data phase (neu co) ket thuc o canh nay
      if (dp_valid && dp_write && !dp_err) begin
        int unsigned nb, lane0;
        nb    = 1 << dp_size;
        lane0 = (dp_addr % STRB) & ~(nb - 1);
        for (int j = 0; j < nb; j++)
          mem[((dp_addr & ~(STRB - 1)) + lane0 + j) % MEM_BYTES] <= HWDATA[(lane0 + j)*8 +: 8];
      end
      err_second <= 1'b0;

      // Lay mau address phase tiep theo
      if (HSEL && HREADY && HTRANS[1]) begin
        dp_valid <= 1'b1;
        dp_write <= HWRITE;
        dp_addr  <= HADDR;
        dp_size  <= HSIZE;
        dp_err   <= in_err_region(HADDR);
        wait_cnt <= WAIT_STATES;
      end else begin
        dp_valid <= 1'b0;
        dp_err   <= 1'b0;
      end
    end
  end

endmodule
