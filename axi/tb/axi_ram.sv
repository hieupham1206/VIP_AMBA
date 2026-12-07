`timescale 1ns/1ps
// Slave bo nho AXI4, dung lam DUT tham chieu cho testbench rieng cua VIP AXI.

module axi_ram #(
  parameter DATA_WIDTH = 32,
  parameter ADDR_WIDTH = 32,
  parameter ID_WIDTH   = 4,
  parameter MEM_BYTES  = 65536
) (
  input wire clk,
  input wire rst_n,

  // Dia chi ghi
  input  wire [ID_WIDTH-1:0]   awid,
  input  wire [ADDR_WIDTH-1:0] awaddr,
  input  wire [7:0]            awlen,
  input  wire [2:0]            awsize,
  input  wire [1:0]            awburst,
  input  wire                  awlock,
  input  wire                  awvalid,
  output reg                   awready,

  // Du lieu ghi
  input  wire [DATA_WIDTH-1:0]     wdata,
  input  wire [(DATA_WIDTH/8)-1:0] wstrb,
  input  wire                      wlast,
  input  wire                      wvalid,
  output reg                       wready,

  // Response ghi
  output reg  [ID_WIDTH-1:0] bid,
  output reg  [1:0]          bresp,
  output reg                 bvalid,
  input  wire                bready,

  // Dia chi doc
  input  wire [ID_WIDTH-1:0]   arid,
  input  wire [ADDR_WIDTH-1:0] araddr,
  input  wire [7:0]            arlen,
  input  wire [2:0]            arsize,
  input  wire [1:0]            arburst,
  input  wire                  arlock,
  input  wire                  arvalid,
  output reg                   arready,

  // Du lieu doc
  output reg  [ID_WIDTH-1:0]   rid,
  output reg  [DATA_WIDTH-1:0] rdata,
  output reg  [1:0]            rresp,
  output reg                   rlast,
  output reg                   rvalid,
  input  wire                  rready
);

  localparam STRB_WIDTH = DATA_WIDTH / 8;
  localparam [1:0] RESP_OKAY = 2'b00, RESP_EXOKAY = 2'b01;

  reg [7:0] mem [0:MEM_BYTES-1] = '{default: 8'h00};   // du lieu doc xac dinh truoc lan ghi dau tien

  // Ham tien ich cho dia chi
  function [ADDR_WIDTH-1:0] next_addr(input [ADDR_WIDTH-1:0] cur, input [ADDR_WIDTH-1:0] start,
                                      input [1:0] burst, input [2:0] size, input [7:0] len);
    reg [ADDR_WIDTH-1:0] nb, wrap_bytes, aligned, base, n;
    begin
      nb         = 1 << size;
      wrap_bytes = nb * (len + 1);
      aligned    = cur & ~(nb - 1);
      case (burst)
        2'b00:   next_addr = start;                       // FIXED
        2'b10: begin                                      // WRAP
          base = start & ~(wrap_bytes - 1);
          n    = aligned + nb;
          next_addr = base + ((n - base) % wrap_bytes);  // khong tran o dinh bo nho
        end
        default: next_addr = aligned + nb;                // INCR
      endcase
    end
  endfunction

  function [ADDR_WIDTH-1:0] bus_base(input [ADDR_WIDTH-1:0] a);
    bus_base = a & ~(STRB_WIDTH - 1);
  endfunction

  function [DATA_WIDTH-1:0] read_word(input [ADDR_WIDTH-1:0] a);
    integer j;
    reg [ADDR_WIDTH-1:0] b;
    begin
      b = bus_base(a);
      for (j = 0; j < STRB_WIDTH; j = j + 1)
        read_word[j*8 +: 8] = mem[(b + j) % MEM_BYTES];
    end
  endfunction

  // Exclusive access monitor (mot reservation)
  reg                  resv_valid;
  reg [ID_WIDTH-1:0]   resv_id;
  reg [ADDR_WIDTH-1:0] resv_addr;
  reg [7:0]            resv_len;
  reg [2:0]            resv_size;

  // Kenh ghi
  reg                  w_active;
  reg [ID_WIDTH-1:0]   w_id;
  reg [ADDR_WIDTH-1:0] w_addr, w_start;
  reg [7:0]            w_len;
  reg [2:0]            w_size;
  reg [1:0]            w_burst;
  reg                  w_excl, w_commit;
  integer              j;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      awready <= 1'b0;
      wready  <= 1'b0;
      bvalid  <= 1'b0;
      bresp   <= RESP_OKAY;
      bid     <= '0;
      w_active <= 1'b0;
      resv_valid <= 1'b0;
    end else begin
      awready <= !w_active && !bvalid && !(awvalid && awready);

      if (awvalid && awready) begin
        w_active <= 1'b1;
        w_id     <= awid;
        w_addr   <= awaddr;
        w_start  <= awaddr;
        w_len    <= awlen;
        w_size   <= awsize;
        w_burst  <= awburst;
        w_excl   <= awlock;
        // Lenh ghi exclusive chi thanh cong khi co reservation khop va con hieu luc
        w_commit <= !awlock || (resv_valid && resv_id == awid && resv_addr == awaddr &&
                                resv_len == awlen && resv_size == awsize);
        wready   <= 1'b1;
      end

      if (w_active && wvalid && wready) begin
        if (w_commit)
          for (j = 0; j < STRB_WIDTH; j = j + 1)
            if (wstrb[j]) mem[(bus_base(w_addr) + j) % MEM_BYTES] <= wdata[j*8 +: 8];
        w_addr <= next_addr(w_addr, w_start, w_burst, w_size, w_len);
        if (wlast) begin
          w_active <= 1'b0;
          wready   <= 1'b0;
          bvalid   <= 1'b1;
          bid      <= w_id;
          bresp    <= (w_excl && w_commit) ? RESP_EXOKAY : RESP_OKAY;
          // Lenh ghi nao da ghi vao dia chi dang reservation thi xoa reservation do
          if (w_commit && resv_valid && bus_base(w_start) == bus_base(resv_addr))
            resv_valid <= 1'b0;
        end
      end

      if (bvalid && bready) bvalid <= 1'b0;

      // Lenh doc exclusive dat reservation (kenh doc o duoi)
      if (arvalid && arready && arlock) begin
        resv_valid <= 1'b1;
        resv_id    <= arid;
        resv_addr  <= araddr;
        resv_len   <= arlen;
        resv_size  <= arsize;
      end
    end
  end

  // Kenh doc
  reg                  r_active;
  reg [ADDR_WIDTH-1:0] r_addr, r_start;
  reg [7:0]            r_len, r_count;
  reg [2:0]            r_size;
  reg [1:0]            r_burst;
  reg [ADDR_WIDTH-1:0] r_next;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      arready  <= 1'b0;
      rvalid   <= 1'b0;
      rresp    <= RESP_OKAY;
      rlast    <= 1'b0;
      rid      <= '0;
      rdata    <= '0;
      r_active <= 1'b0;
    end else begin
      arready <= !r_active && !(arvalid && arready);

      if (arvalid && arready) begin
        r_active <= 1'b1;
        r_start  <= araddr;
        r_len    <= arlen;
        r_size   <= arsize;
        r_burst  <= arburst;
        r_count  <= 8'd0;
        r_addr   <= next_addr(araddr, araddr, arburst, arsize, arlen);
        rvalid   <= 1'b1;
        rid      <= arid;
        rresp    <= arlock ? RESP_EXOKAY : RESP_OKAY;
        rdata    <= read_word(araddr);
        rlast    <= (arlen == 0);
      end else if (r_active && rvalid && rready) begin
        if (r_count == r_len) begin
          r_active <= 1'b0;
          rvalid   <= 1'b0;
          rlast    <= 1'b0;
        end else begin
          r_count <= r_count + 1;
          rdata   <= read_word(r_addr);
          rlast   <= (r_count + 1 == r_len);
          r_addr  <= next_addr(r_addr, r_start, r_burst, r_size, r_len);
        end
      end
    end
  end

endmodule
