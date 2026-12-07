`timescale 1ns/1ps
// RAM AXI4 co cai san loi, dung cho axi_buggy_ram_test:
//   #1 RDATA XOR o 0x100-0x1FF       #3 SLVERR khi ghi vao 0x300-0x3FF
//   #2 bo qua WSTRB                  #4 BVALID ha truoc BREADY (0x500-0x5FF)

module axi_ram_buggy #(
  parameter DATA_WIDTH = 32,
  parameter ADDR_WIDTH = 32,
  parameter ID_WIDTH = 4
) (
  input wire clk,
  input wire rst_n,
  
  // Dia chi ghi
  input wire [ID_WIDTH-1:0] awid,
  input wire [ADDR_WIDTH-1:0] awaddr,
  input wire [7:0] awlen,
  input wire [1:0] awburst,
  input wire awvalid,
  output reg awready,
  
  // Du lieu ghi
  input wire [DATA_WIDTH-1:0] wdata,
  input wire [(DATA_WIDTH/8)-1:0] wstrb,
  input wire wlast,
  input wire wvalid,
  output reg wready,
  
  // Response ghi
  output reg [ID_WIDTH-1:0] bid,
  output reg [1:0] bresp,
  output reg bvalid,
  input wire bready,
  
  // Dia chi doc
  input wire [ID_WIDTH-1:0] arid,
  input wire [ADDR_WIDTH-1:0] araddr,
  input wire [7:0] arlen,
  input wire [1:0] arburst,
  input wire arvalid,
  output reg arready,
  
  // Du lieu doc
  output reg [ID_WIDTH-1:0] rid,
  output reg [DATA_WIDTH-1:0] rdata,
  output reg [1:0] rresp,
  output reg rlast,
  output reg rvalid,
  input wire rready
);

  // bo nho 4 KB
  reg [7:0] mem [0:4095] = '{default: 8'h00};
  
  // Trang thai ghi
  reg [ID_WIDTH-1:0] w_id;
  reg [ADDR_WIDTH-1:0] w_addr;
  reg [1:0] w_burst;
  reg w_active;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      awready <= 0;
      wready  <= 0;
      bvalid  <= 0;
      bresp   <= 0;
      w_active <= 0;
      w_burst <= 2'b01;
    end else begin
      // Ha cac tin hieu mac dinh
      awready <= 0;
      wready  <= 0;

      // Chot AW va chuyen sang nhan W
      if (!w_active && !bvalid) begin
        if (awvalid) begin // AWREADY mot chu ky
          awready <= 1'b1;
          w_addr <= awaddr;
          w_burst <= awburst;
          w_id <= awid;
          w_active <= 1'b1;
        end
      end 
      else if (w_active && !bvalid) begin
        wready <= 1'b1; // Giu WREADY cao de nhan du lieu
        if (wvalid && wready) begin // Co handshake
          // #2: ghi tat ca lane
          mem[w_addr & 12'hFFF]     <= wdata[7:0];
          mem[(w_addr+1) & 12'hFFF] <= wdata[15:8];
          mem[(w_addr+2) & 12'hFFF] <= wdata[23:16];
          mem[(w_addr+3) & 12'hFFF] <= wdata[31:24];
          if (w_burst != 2'b00) begin
            w_addr <= w_addr + 4;
          end
          if (wlast) begin
            w_active <= 0;
            wready <= 0;
            bvalid <= 1;
            bid <= w_id;
            
            // #3
            if ((w_addr & 12'hFFF) >= 12'h300 && (w_addr & 12'hFFF) <= 12'h3FF) begin
              bresp <= 2'b10;
            end else begin
              bresp <= 0;
            end
          end
        end
      end

      if (bvalid) begin
        // #4: BVALID xuong thap lai khi chua co BREADY (A3.2.1)
        if (!bready && ((w_addr & 12'hFFF) >= 12'h500 && (w_addr & 12'hFFF) <= 12'h5FF)) begin
           bvalid <= 0;
        end else if (bready) begin
           bvalid <= 0;
        end
      end
    end
  end

  // Logic doc
  reg [ID_WIDTH-1:0] r_id;
  reg [ADDR_WIDTH-1:0] r_addr;
  reg [1:0] r_burst;
  reg [7:0] r_len;
  reg [7:0] r_count;
  reg r_active;
  logic [31:0] read_val;
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      arready <= 0;
      rvalid  <= 0;
      rresp   <= 0;
      rlast   <= 0;
      r_active <= 0;
      r_addr <= 0;
      r_burst <= 2'b01;
    end else begin
      arready <= 0;
      
      if (!r_active) begin
        if (arvalid && !arready && !rvalid) begin
          arready <= 1;
          r_id <= arid;
          r_len <= arlen;
          r_burst <= arburst;
          r_count <= 0;
          r_active <= 1;
          
          read_val = { mem[(araddr+3) & 12'hFFF], mem[(araddr+2) & 12'hFFF], mem[(araddr+1) & 12'hFFF], mem[araddr & 12'hFFF] };
          
          // #1
          if ((araddr & 12'hFFF) >= 12'h100 && (araddr & 12'hFFF) <= 12'h1FF) begin
             read_val = read_val ^ 32'hDEAD_BEEF;
          end
          
          // Beat dau tien
          rvalid <= 1;
          rid <= arid;
          rresp <= 0;
          rlast <= (arlen == 0);
          rdata <= read_val;
          r_addr <= (arburst == 2'b00) ? araddr : (araddr + 4); // tang truoc cho beat sau
        end
      end
      else begin
        if (rvalid && rready) begin
          if (r_count == r_len) begin
            r_active <= 0;
            rvalid <= 0;
            rlast <= 0;
          end else begin
            r_count <= r_count + 1;
            rlast <= (r_count + 1 == r_len);
            
            read_val = { mem[(r_addr+3) & 12'hFFF], mem[(r_addr+2) & 12'hFFF], mem[(r_addr+1) & 12'hFFF], mem[r_addr & 12'hFFF] };
            
            // #1
            if ((r_addr & 12'hFFF) >= 12'h100 && (r_addr & 12'hFFF) <= 12'h1FF) begin
               read_val = read_val ^ 32'hDEAD_BEEF;
            end
            
            rdata <= read_val;
            if (r_burst != 2'b00) begin
              r_addr <= r_addr + 4;
            end
          end
        end
      end
    end
  end

endmodule
