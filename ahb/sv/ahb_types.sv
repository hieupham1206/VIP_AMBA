`ifndef AHB_TYPES_SV
`define AHB_TYPES_SV

// Cac loai transfer AHB (HTRANS)
typedef enum logic [1:0] {
  AHB_IDLE   = 2'b00,
  AHB_BUSY   = 2'b01,
  AHB_NONSEQ = 2'b10,
  AHB_SEQ    = 2'b11
} ahb_trans_e;

// Cac loai burst AHB (HBURST)
typedef enum logic [2:0] {
  AHB_SINGLE = 3'b000,
  AHB_INCR   = 3'b001,
  AHB_WRAP4  = 3'b010,
  AHB_INCR4  = 3'b011,
  AHB_WRAP8  = 3'b100,
  AHB_INCR8  = 3'b101,
  AHB_WRAP16 = 3'b110,
  AHB_INCR16 = 3'b111
} ahb_burst_e;

// Kich thuoc transfer AHB (HSIZE)
typedef enum logic [2:0] {
  AHB_SIZE_8   = 3'b000, // 8 bits
  AHB_SIZE_16  = 3'b001, // 16 bits
  AHB_SIZE_32  = 3'b010, // 32 bits
  AHB_SIZE_64  = 3'b011, // 64 bits
  AHB_SIZE_128 = 3'b100, // 128 bits
  AHB_SIZE_256 = 3'b101, // 256 bits
  AHB_SIZE_512 = 3'b110, // 512 bits
  AHB_SIZE_1024= 3'b111  // 1024 bits
} ahb_size_e;

// Response AHB (HRESP)
typedef enum logic {
  AHB_OKAY  = 1'b0,
  AHB_ERROR = 1'b1
} ahb_resp_e;

// Chieu transfer AHB (HWRITE)
typedef enum logic {
  AHB_READ  = 1'b0,
  AHB_WRITE = 1'b1
} ahb_direction_e;

// Tiem loi giao thuc phia master (gan tren item, thuong tu callback
// ahb_master_driver_cb). Protocol checker phai bat duoc tung loai.
typedef enum {
  AHB_INJ_NONE,
  AHB_INJ_UNALIGNED,            // HADDR khong can theo HSIZE              -> ALIGNMENT
  AHB_INJ_ADDR_CHANGE_IN_WAIT,  // HADDR doi khi HREADY = 0                -> ADDR_STABLE
  AHB_INJ_SIZE_CHANGE_IN_BURST, // beat SEQ co HSIZE khac                  -> BURST_HSIZE_CONST
  // phia slave (ahb_slave_driver_cb)
  AHB_INJ_SLV_ERROR_ONE_CYCLE,  // ERROR chi dai 1 chu ky                  -> ERROR_CYCLE1
  AHB_INJ_SLV_RDATA_X           // HRDATA = X khi doc xong                 -> NO_X_HRDATA, scoreboard
} ahb_inject_e;

// Gioi han do rong cua phan VIP viet bang class. Do rong interface dat bang
// AHB_IF_DATA_WIDTH (mac dinh 32); bus rong hon thi override ca hai bang +define+.
`ifndef AHB_IF_DATA_WIDTH
  `define AHB_IF_DATA_WIDTH 32
`endif
`ifndef AHB_MAX_DATA_WIDTH_CFG
  `define AHB_MAX_DATA_WIDTH_CFG 256
`endif
parameter int AHB_MAX_ADDR_WIDTH = 32;
parameter int AHB_MAX_DATA_WIDTH = `AHB_MAX_DATA_WIDTH_CFG;

`endif // AHB_TYPES_SV
