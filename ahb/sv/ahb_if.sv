// Interface AHB, co clocking block va SVA.
`ifndef AHB_IF_SV
`define AHB_IF_SV

`ifndef AHB_IF_DATA_WIDTH
  `define AHB_IF_DATA_WIDTH 32
`endif

interface ahb_if #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = `AHB_IF_DATA_WIDTH
)(
  input logic HCLK,
  input logic HRESETn
);

  // Tin hieu address va control phase
  wire [ADDR_WIDTH-1:0]  HADDR;
  wire [1:0]             HTRANS;
  wire                   HWRITE;
  wire [2:0]             HSIZE;
  wire [2:0]             HBURST;
  wire [3:0]             HPROT;
  wire                   HMASTLOCK; // Tuy chon
  
  // Tin hieu data phase
  wire [DATA_WIDTH-1:0]  HWDATA;
  wire [DATA_WIDTH-1:0]  HRDATA;
  wire                   HREADY;     // ready muc bus (input cua moi slave va cua master)
  wire                   HRESP;

  // Chon slave va ready output cua slave.
  //   HSEL la net pull-up: testbench chi co mot slave co the de ho
  //   (coi nhu duoc chon). Testbench nhieu slave lai mot HSEL cho moi
  //   interface slave tu bo giai ma dia chi.
  //   VIP slave lai HREADYOUT. Khi hready_from_slave = 1 (mac dinh,
  //   mot slave) interface noi thang no sang HREADY; testbench nhieu slave
  //   xoa bit nay va lai HREADY tu mux HREADYOUT cua minh.
  tri1                   HSEL;
  wire                   HREADYOUT;
  bit                    hready_from_slave = 1'b1;
  assign HREADY = hready_from_slave ? HREADYOUT : 1'bz;

  // Bat/tat assertion cua interface: environment xoa khi has_checker = 0
  bit sva_en = 1'b1;

  // Ready cua slave tren interface nay, dung cho cac rule ve response cua
  // chinh slave: la HREADYOUT khi co nguoi lai (VIP slave, slave sau decoder
  // hoac interconnect, khi HREADY cua bus co the bi slave khac giu thap),
  // con lai la HREADY (phia master cua bus)
  wire                   slave_ready = (HREADYOUT === 1'bz) ? HREADY : HREADYOUT;

  // Clocking block cua master
  clocking master_cb @(posedge HCLK);
    default input #1step output #1;
    input  HREADY;
    input  HRDATA;
    input  HRESP;
    
    output HADDR;
    output HTRANS;
    output HWRITE;
    output HSIZE;
    output HBURST;
    output HPROT;
    output HMASTLOCK;
    output HWDATA;
  endclocking

  // Clocking block cua slave
  clocking slave_cb @(posedge HCLK);
    default input #1step output #1;
    input  HADDR;
    input  HTRANS;
    input  HWRITE;
    input  HSIZE;
    input  HBURST;
    input  HPROT;
    input  HMASTLOCK;
    input  HWDATA;
    input  HSEL;
    input  HREADY;

    output HREADYOUT;
    output HRDATA;
    output HRESP;
  endclocking

  // Clocking block cua monitor
  clocking monitor_cb @(posedge HCLK);
    default input #1step;
    input HADDR;
    input HTRANS;
    input HWRITE;
    input HSIZE;
    input HBURST;
    input HPROT;
    input HMASTLOCK;
    input HWDATA;
    
    input HRDATA;
    input HREADY;
    input HRESP;
    input HSEL;
    input slave_ready;
  endclocking

  // Cac assertion SVA concurrent theo giao thuc (ARM IHI 0033A)
  // Ten rule giong ahb_protocol_checker. Loi duoc bao qua UVM
  // (UVM_ERROR, dung duoc lam token cho +VIP_EXPECT).
  // Compile voi +define+VIP_NO_SVA de bo chung.
`ifndef VIP_NO_SVA
  function automatic void sva_fail(string rule, string msg);
    uvm_pkg::uvm_report_error("AHB_SVA", $sformatf("[%s] %s (%m)", rule, msg), uvm_pkg::UVM_NONE, `__FILE__, `__LINE__);
  endfunction

  // Dia chi can theo kich thuoc transfer
  a_alignment: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HTRANS[1] === 1'b1) |-> ((HADDR & ((1 << HSIZE) - 1)) == 0))
    else sva_fail("ALIGNMENT", "HADDR not aligned to HSIZE");

  // SEQ khong duoc di ngay sau mot IDLE da duoc nhan
  a_idle_to_seq: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HREADY && HTRANS == 2'b00) |=> (HTRANS != 2'b11))
    else sva_fail("HTRANS_IDLE_TO_SEQ", "SEQ transfer directly after IDLE");

  // Data phase la transfer (NONSEQ/SEQ) cua slave tren bus nay
  // (HSEL cao luc address phase duoc nhan); neu khong thi no thuoc slave khac
  // trong he nhieu slave va HRESP cua no khong thay duoc o day
  logic dp_own = 1'b0;
  always @(posedge HCLK or negedge HRESETn)
    if (!HRESETn)     dp_own <= 1'b0;
    else if (HREADY)  dp_own <= HTRANS[1] && (HSEL !== 1'b0);

  // Address phase dang cho phai giu nguyen khi data phase truoc bi keo dai
  // (tru luc dang tra ERROR, khi do master duoc huy no; chi xet khi data
  // phase la transfer cua slave nay, xem dp_own)
  a_addr_ctrl_stable: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HTRANS[1] && !HREADY && !HRESP && dp_own) |=>
      ($stable(HADDR) && $stable(HTRANS) && $stable(HWRITE) && $stable(HSIZE) && $stable(HBURST) &&
       $stable(HPROT) && $stable(HMASTLOCK)))
    else sva_fail("ADDR_STABLE", "Address/control changed while HREADY low");

  // ERROR phai dai hai chu ky
  a_error_cycle1: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    $rose(HRESP) |-> !HREADY)
    else sva_fail("ERROR_CYCLE1", "First cycle of ERROR response must have HREADY=0");
  a_error_cycle2: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HRESP && !HREADY) |=> (HRESP && HREADY))
    else sva_fail("ERROR_CYCLE2_READY", "Second cycle of ERROR response must have HREADY=1, HRESP=1");

  // Khong co X/Z tren address/control cua transfer dang chay, va tren HREADY
  a_no_x_addr: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HTRANS[1] === 1'b1) |-> !$isunknown({HADDR, HWRITE, HSIZE, HBURST}))
    else sva_fail("NO_X_ADDR", "Address/control X/Z during an active transfer");
  a_no_x_hready: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    !$isunknown(HREADY))
    else sva_fail("NO_X_CTRL", "HREADY is X/Z");

  // Kich thuoc transfer khong vuot do rong bus du lieu
  a_hsize_limit: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HTRANS[1] === 1'b1) |-> ((8 << HSIZE) <= DATA_WIDTH))
    else sva_fail("HSIZE_LIMIT", "HSIZE exceeds the data bus width");

  // Transfer IDLE va BUSY phai duoc slave dang chon tra OKAY khong co
  // wait state
  a_idle_busy_zero_wait: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    (HREADY && HSEL !== 1'b0 && HTRANS[1] === 1'b0) |=> (slave_ready && !HRESP))
    else sva_fail("IDLE_BUSY_ZERO_WAIT", "IDLE/BUSY transfer without a zero wait state OKAY response");

  // HTRANS luon xac dinh sau reset
  a_no_x_htrans: assert property (@(posedge HCLK) disable iff (!HRESETn || !sva_en)
    !$isunknown(HTRANS))
    else sva_fail("NO_X_HTRANS", "HTRANS is X/Z");

  // HTRANS la IDLE trong reset
  // gia tri reset xet tu canh thu hai cua reset (giong protocol checker)
  a_reset_htrans: assert property (@(posedge HCLK) !HRESETn && $past(!HRESETn) |-> (HTRANS === 2'b00))
    else sva_fail("RESET_VALUES_HTRANS", "HTRANS not IDLE during reset");

  // Functional coverage cho cac kich ban giao thuc
  c_write:      cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HREADY && HTRANS[1] && HWRITE);
  c_read:       cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HREADY && HTRANS[1] && !HWRITE);
  c_seq_beat:   cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HREADY && HTRANS == 2'b11);
  c_wait_state: cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) !HREADY && !HRESP);
  c_error:      cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HRESP && !HREADY ##1 HRESP && HREADY);
  c_narrow:     cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HREADY && HTRANS[1] && HSIZE < 3'b010);
  c_pipelined:  cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) (HREADY && HTRANS[1]) ##1 (HREADY && HTRANS[1]));
  c_busy:       cover property (@(posedge HCLK) disable iff (!HRESETn || !sva_en) HREADY && HTRANS == 2'b01);
`endif

endinterface

`endif // AHB_IF_SV
