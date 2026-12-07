`timescale 1ns/1ps
//-------------------------------------------------------------
// File    : APB_Slave.v
// Origin  : GitHub - Divyajyotipatra10/APB_UART_SLAVE
// License : Open-Source / Academic
// Notes   : APB UART slave interface with race-condition timing bugs
//           between SETUP and ACCESS phases.
//-------------------------------------------------------------

module APB_Slave #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter MEM_DEPTH  = 4
)(
    input                            PCLK,           // Global Clock signal
    input                            PResetn,        // Active low Reset
    input  [ADDR_WIDTH-1:0]          PADDR,          // Address bus
    input                            PSELx,          // Select signal
    input                            PWRITE,         // 1->Write, 0->Read
    input                            PENABLE,        // Enable signal
    input  [DATA_WIDTH/8-1:0]        PWSTRB,         // Byte strobes
    input  [DATA_WIDTH-1:0]          PWDATA,         // Write data
    output [DATA_WIDTH-1:0]          PRDATA,         // Read data
    output                           PREADY,         // Ready
    output                           PSLVERR,        // Slave error
    
    output [5:0]                     uart_ctrl_reg,  // Control reg
    output [7:0]                     tx_fifo_data,   // TX FIFO data
    input  [7:0]                     rx_fifo_data,   // RX FIFO data
    input  [7:0]                     uart_stat_reg,  // Status reg
    output                           wren_tx,        // Write Enable for tx 
    output                           rden_rx         // Read Enable for rx
);

  localparam IDLE = 2'b00, SETUP = 2'b01, ACCESS = 2'b10;
  localparam FIFO_WRIDLE = 2'b00, FIFO_WR = 2'b01;
  localparam FIFO_RDIDLE = 2'b00, FIFO_RD = 2'b01, FIFO_WAIT = 2'b10;

  reg [ADDR_WIDTH-1:0] p_addr   = 32'd0;
  reg [DATA_WIDTH-1:0] p_wdata  = 32'd0;
  reg [DATA_WIDTH-1:0] p_rdata  = 32'd0;
  reg                  p_ready  = 1'b0;
  reg                  p_slverr = 1'b0;
  reg [1:0]            p_state  = IDLE;
  reg [1:0]            p_nstate = IDLE;
  reg [1:0]            fifo_wr_state = FIFO_WRIDLE;
  reg [1:0]            fifo_rd_state = FIFO_RDIDLE;
  reg                  fifo_rd_done  = 1'b0;
  reg                  wren_reg      = 1'b0;
  reg                  rden_reg      = 1'b0;
  reg [DATA_WIDTH-1:0] p_mem [0:MEM_DEPTH-1];
  integer i = 0;

  initial begin
    for(i = 0; i < MEM_DEPTH; i = i + 1) p_mem[i] <= 32'h00000000; 
  end

  assign PSLVERR       = p_slverr;
  assign PRDATA        = p_rdata;
  assign PREADY        = p_ready;
  assign wren_tx       = wren_reg;
  assign rden_rx       = rden_reg;
  assign uart_ctrl_reg = p_mem[1][5:0];
  assign tx_fifo_data  = p_mem[0][7:0];

  wire   apb_handshake    = PSELx & PENABLE & PREADY;
  wire   tx_fifo_wr_flag  = (p_addr == 0) & apb_handshake & (!uart_stat_reg[3]);
  wire   rx_fifo_rd_flag  = ((PADDR>>2) == 3) & PSELx & PENABLE & (!uart_stat_reg[6]);
  wire   slv_errr         = (p_state == SETUP) & (((PADDR>>2)>=MEM_DEPTH)|(PWRITE & ((PADDR>>2)>=2)));
  wire   tx_fifo_full_wait= (((PADDR>>2)==0) & uart_stat_reg[3]);
  wire   rx_fifo_wait     = (!fifo_rd_done & (PADDR >> 2 == 3));

  always @(posedge PCLK) begin
    if(!PResetn) p_state <= IDLE;
    else         p_state <= p_nstate;
  end

  always @(posedge PCLK) begin
    if(!PResetn) begin
      fifo_wr_state <= FIFO_WRIDLE;
      wren_reg <= 0;
    end  
    else begin
      case(fifo_wr_state)
        FIFO_WRIDLE: begin
          if(tx_fifo_wr_flag) begin 
            wren_reg <= 1;
            fifo_wr_state <= FIFO_WR;
          end
        end
        FIFO_WR: begin
          wren_reg <= 0;
          fifo_wr_state <= FIFO_WRIDLE;
        end
        default: fifo_wr_state <= FIFO_WRIDLE;
      endcase
    end
  end

  always @(posedge PCLK) begin
    if(!PResetn) begin
      fifo_rd_state <= FIFO_RDIDLE;
      rden_reg <= 0;
      fifo_rd_done <= 0;
    end
    else begin
      case(fifo_rd_state)
        FIFO_RDIDLE: begin
          fifo_rd_done <= 0;
          if(rx_fifo_rd_flag) begin
            rden_reg <= 1;
            fifo_rd_state <= FIFO_RD;
          end 
        end
        FIFO_RD: begin
          rden_reg <= 0;
          fifo_rd_state <= FIFO_WAIT;
        end
        FIFO_WAIT: begin
          if(apb_handshake) begin
            fifo_rd_done <= 0;
            fifo_rd_state <= FIFO_RDIDLE;
          end
          else fifo_rd_done <= 1; 
        end
        default: fifo_rd_state <= FIFO_RDIDLE;
      endcase
    end
  end

  always @(posedge PCLK) begin
    if(!PResetn) begin
      p_slverr <= 0;
      p_addr   <= 0;
      p_wdata  <= 0;
      p_rdata  <= 0;
      p_ready  <= 0;
    end
    else begin
      p_mem[2][7:0] <= uart_stat_reg;
      p_mem[3][7:0] <= rx_fifo_data;
      case(p_state)
        SETUP: begin
          if(PSELx & PENABLE) begin
            p_addr   = PADDR >> 2 ;
            if(slv_errr) p_slverr = 1;
            else         p_slverr = 0;
            
            if(PWRITE) begin
              p_wdata  = PWDATA;
              if(tx_fifo_full_wait) p_ready <= 0;
              else p_ready  = 1;
            end
            else begin
              p_rdata  = p_mem[PADDR >> 2];
              if(rx_fifo_wait) p_ready <= 0;
              else p_ready  = 1;
            end
          end
        end 
        ACCESS: begin
          if(PSELx & PENABLE & PREADY) begin 
            if(PWRITE & (p_addr < 2)) begin
              for(i = 0; i<(DATA_WIDTH/8); i = i+1) begin
                if(PWSTRB[i]) p_mem[p_addr][(8*i)+:8] <= p_wdata[(8*i)+:8];
              end
            end
            p_ready <= 0;
          end
          else begin
            if(PWRITE) begin
              if(tx_fifo_full_wait) p_ready <= 0;
              else p_ready <= 1;
            end
            else begin
              if(fifo_rd_done) begin
                p_rdata <= p_mem[p_addr];
                p_ready <= 1;
              end
              else p_ready <= 0;
            end
          end
        end
        default: begin
          p_slverr <= p_slverr;
          p_addr   <= p_addr;
          p_wdata  <= p_wdata;
          p_rdata  <= p_rdata;
          p_ready  <= p_ready;
        end
      endcase
    end
  end

  always @(*) begin
    case(p_state)
      IDLE: begin
        if(PSELx) p_nstate = SETUP;
        else      p_nstate = IDLE; 
      end
      SETUP: begin
        if(!PSELx)               p_nstate = IDLE;
        else if(PSELx & !PENABLE) p_nstate = SETUP;
        else if(PSELx & PENABLE)  p_nstate = ACCESS;
        else                     p_nstate = SETUP;
      end
      ACCESS: begin
        if(PSELx & !PENABLE) p_nstate = SETUP;
        else                 p_nstate = IDLE;
      end
      default: p_nstate = IDLE;
    endcase
  end

endmodule
