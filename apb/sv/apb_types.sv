// Cac kieu du lieu APB.

`ifndef APB_TYPES_SV
`define APB_TYPES_SV

  // Tham so mac dinh co the cau hinh
  parameter int APB_MAX_ADDR_WIDTH  = 32;
  parameter int APB_MAX_DATA_WIDTH  = 32;
  parameter int APB_MAX_STRB_WIDTH  = APB_MAX_DATA_WIDTH / 8;

  // Phien ban APB
  typedef enum bit [1:0] {
    APB3 = 2'b00,
    APB4 = 2'b01
  } apb_version_e;

  // Chieu transfer APB
  typedef enum bit {
    APB_READ  = 1'b0,
    APB_WRITE = 1'b1
  } apb_direction_e;

  // Response APB (APB4)
  typedef enum bit {
    APB_OKAY   = 1'b0,
    APB_SLVERR = 1'b1
  } apb_resp_e;

  // Trang thai FSM cua APB
  // Tiem loi giao thuc phia master (gan tren item, thuong tu callback
  // apb_master_driver_cb); checker phai bat duoc tung loai
  typedef enum {
    APB_INJ_NONE,
    APB_INJ_NO_SETUP,            // ACCESS khong co chu ky SETUP       -> PENABLE_SETUP_DEASSERT
    APB_INJ_ADDR_CHANGE_IN_WAIT, // PADDR doi trong ACCESS dang cho    -> PADDR_STABLE_IN_ACCESS
    APB_INJ_ABORT,               // PSEL/PENABLE ha truoc PREADY       -> TRANSFER_ABORTED
    APB_INJ_STRB_ON_READ,        // PSTRB != 0 khi doc                 -> PSTRB_READ_ZERO
    // phia slave (apb_slave_driver_cb)
    APB_INJ_SLV_PSLVERR_IN_WAIT, // PSLVERR CAO trong wait state       -> PSLVERR_BEFORE_PREADY, PSLVERR_OUTSIDE_ACCESS
    APB_INJ_SLV_RDATA_X          // PRDATA = X khi doc xong            -> NO_X_PRDATA, scoreboard
  } apb_inject_e;

  typedef enum bit [1:0] {
    APB_ST_IDLE   = 2'b00,
    APB_ST_SETUP  = 2'b01,
    APB_ST_ACCESS = 2'b10
  } apb_state_e;

  // Bao ve APB (PPROT[2:0] cua APB4)
  typedef struct packed {
    bit privileged;    // PPROT[0]: 0=normal, 1=privileged
    bit nonsecure;     // PPROT[1]: 0=secure, 1=non-secure
    bit instruction;   // PPROT[2]: 0=data, 1=instruction
  } apb_prot_t;

`endif // APB_TYPES_SV
