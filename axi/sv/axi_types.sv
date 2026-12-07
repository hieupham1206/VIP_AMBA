`ifndef AXI_TYPES_SV
`define AXI_TYPES_SV

// Hang so do rong bus toi da (override bang `+define+` khi compile)
`ifndef AXI_MAX_ADDR_WIDTH
  `define AXI_MAX_ADDR_WIDTH 32
`endif
`ifndef AXI_IF_DATA_WIDTH
  `define AXI_IF_DATA_WIDTH 32
`endif
`ifndef AXI_MAX_DATA_WIDTH
  `define AXI_MAX_DATA_WIDTH 64
`endif
`ifndef AXI_MAX_ID_WIDTH
  `define AXI_MAX_ID_WIDTH 8
`endif

parameter int AXI_MAX_ADDR_WIDTH = `AXI_MAX_ADDR_WIDTH;
parameter int AXI_MAX_DATA_WIDTH = `AXI_MAX_DATA_WIDTH;
parameter int AXI_MAX_STRB_WIDTH = AXI_MAX_DATA_WIDTH / 8;
parameter int AXI_MAX_ID_WIDTH   = `AXI_MAX_ID_WIDTH;

// Loai burst AXI
typedef enum bit [1:0] {
  AXI_BURST_FIXED = 2'b00,
  AXI_BURST_INCR  = 2'b01,
  AXI_BURST_WRAP  = 2'b10,
  AXI_BURST_RSVD  = 2'b11
} axi_burst_e;

// Loai response AXI
typedef enum bit [1:0] {
  AXI_RESP_OKAY   = 2'b00,
  AXI_RESP_EXOKAY = 2'b01,
  AXI_RESP_SLVERR = 2'b10,
  AXI_RESP_DECERR = 2'b11
} axi_resp_e;

// Chieu transfer AXI (cung ma voi apb/ahb_direction_e)
typedef enum bit {
  AXI_READ  = 1'b0,
  AXI_WRITE = 1'b1
} axi_direction_e;

// Tiem loi giao thuc phia master (gan tren item, thuong tu callback
// axi_master_driver_cb); protocol checker phai bat duoc tung loai
typedef enum {
  AXI_INJ_NONE,
  AXI_INJ_WLAST_EARLY,   // WLAST o giua burst                -> WLAST_POSITION
  AXI_INJ_WLAST_DROP,    // khong co WLAST o beat cuoi        -> WLAST_NOT_EARLY / WLAST_MATCH_AWLEN
  // phia slave (axi_slave_driver_cb)
  AXI_INJ_SLV_EXOKAY_NORMAL, // EXOKAY cho truy cap thuong      -> BRESP/RRESP_EXOKAY_MATCH, scoreboard
  AXI_INJ_SLV_RDATA_X        // RDATA = X o moi beat doc        -> NO_X_RDATA, scoreboard
} axi_inject_e;

// Bien the giao thuc AXI
typedef enum {
  AXI4,
  AXI4_LITE
} axi_protocol_e;

// Loai lock AXI
// AxLOCK cua AXI4 chi co mot bit: khong co transfer locked kieu AXI3
typedef enum bit {
  AXI_LOCK_NORMAL    = 1'b0,
  AXI_LOCK_EXCLUSIVE = 1'b1
} axi_lock_e;

// Loai tiem loi AXI (co theo bit, ghep duoc voi nhau)
typedef enum int {
  AXI_ERR_NONE           = 0,
  AXI_ERR_BRESP_SLVERR   = 1,   // Tiem SLVERR tren kenh B
  AXI_ERR_BRESP_DECERR   = 2,   // Tiem DECERR tren kenh B
  AXI_ERR_RRESP_SLVERR   = 4,   // Tiem SLVERR tren kenh R
  AXI_ERR_RRESP_DECERR   = 8,   // Tiem DECERR tren kenh R
  AXI_ERR_WLAST_CORRUPT  = 16,  // Khong gui WLAST (lam hong giao thuc)
  AXI_ERR_RDATA_CORRUPT  = 32   // Tra du lieu doc bi sai
} axi_err_inject_e;

`endif
