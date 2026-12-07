// Slave AHB-Lite co cai san loi, dung cho ahb_buggy_slave_test va
// ahb_single_rw_test (chi transfer word 32 bit):
//   #1 chen 1 wait state o data phase ghi moi khi bo dem 4 bit tu chay
//      bang 5 (hop le, truong hop doi chung: khong duoc bao loi)
//   #2 HRDATA = 0xDEADBEEF khi doc o 0x10
//   #3 ERROR chi 1 chu ky o 0x20 (HREADYOUT cao ngay chu ky dau)
module ahb_slave_buggy #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
)(
  input  logic                  HCLK,
  input  logic                  HRESETn,
  input  logic [ADDR_WIDTH-1:0] HADDR,
  input  logic [1:0]            HTRANS,
  input  logic                  HWRITE,
  input  logic [2:0]            HSIZE,
  input  logic [2:0]            HBURST,
  input  logic [3:0]            HPROT,
  input  logic                  HMASTLOCK,
  input  logic [DATA_WIDTH-1:0] HWDATA,
  
  // slave duy nhat tren bus: khong co input HREADY
  input  logic                  HSEL, 
  
  output logic [DATA_WIDTH-1:0] HRDATA,
  output logic                  HREADYOUT,
  output logic                  HRESP
);

  // Cac trang thai AHB
  typedef enum logic [1:0] {
    ST_IDLE   = 2'b00,
    ST_READ   = 2'b01,
    ST_WRITE  = 2'b10
  } state_e;

  state_e state, next_state;
  
  // Bo nho trong (1KB)
  logic [7:0] mem [0:1023] = '{default: 8'h00};
  
  // Chot dia chi cho data phase
  logic [ADDR_WIDTH-1:0] latched_addr;
  logic [2:0]            latched_size;

  // bo dem tu chay cho loi #1
  logic [3:0] bug_counter;

  // Logic may trang thai
  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      state <= ST_IDLE;
      latched_addr <= '0;
      latched_size <= '0;
      bug_counter <= '0;
    end else begin
      bug_counter <= bug_counter + 1;
      if (HREADYOUT) begin
        if (HSEL && HTRANS inside {2'b10, 2'b11}) begin // NONSEQ hoac SEQ
          latched_addr <= HADDR;
          latched_size <= HSIZE;
          if (HWRITE)
            state <= ST_WRITE;
          else
            state <= ST_READ;
        end else begin
          state <= ST_IDLE;
        end
      end
    end
  end

  // Logic data phase
  always_comb begin
    HREADYOUT = 1'b1;
    HRESP     = 1'b0; // OKAY
    HRDATA    = '0;

    // Mac dinh: ready va OKAY
    
    // #1
    if (state == ST_WRITE) begin
      if (bug_counter == 4'h5) begin
        HREADYOUT = 1'b0;
      end
    end

    // Chi truyen du lieu khi HREADY = 1
    if (HREADYOUT && state != ST_IDLE) begin
      int idx;
      if (state == ST_WRITE) begin
        // Ghi vao mem
        idx = latched_addr[9:0];
        if (latched_size == 3'b010) begin // 32-bit
          mem[idx]   = HWDATA[7:0];
          mem[idx+1] = HWDATA[15:8];
          mem[idx+2] = HWDATA[23:16];
          mem[idx+3] = HWDATA[31:24];
        end
      end else if (state == ST_READ) begin
        // Doc tu mem
        idx = latched_addr[9:0];
        if (latched_size == 3'b010) begin // 32-bit
          HRDATA[7:0]   = mem[idx];
          HRDATA[15:8]  = mem[idx+1];
          HRDATA[23:16] = mem[idx+2];
          HRDATA[31:24] = mem[idx+3];
          
          // #2
          if (idx == 10'h010) begin
            HRDATA = 32'hDEADBEEF;
          end
          
          // #3: IHI 0033A 5.1.3 yeu cau HREADYOUT thap o chu ky ERROR dau tien
          if (idx == 10'h020) begin
            HRESP = 1'b1;     // ERROR
            HREADYOUT = 1'b1;
          end
        end
      end
    end
  end

endmodule
