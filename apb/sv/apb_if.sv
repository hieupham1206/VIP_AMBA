// Interface APB, co clocking block va SVA.

`timescale 1ns/1ps

`ifndef APB_IF_SV
`define APB_IF_SV

interface apb_if #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
)(
  input logic PCLK,
  input logic PRESETn
);

  localparam int STRB_WIDTH = DATA_WIDTH / 8;

  // Tin hieu APB
  wire [ADDR_WIDTH-1:0]  PADDR;
  wire                   PSEL;
  wire                   PENABLE;
  wire                   PWRITE;
  wire [DATA_WIDTH-1:0]  PWDATA;
  wire [STRB_WIDTH-1:0]  PSTRB;
  wire [2:0]             PPROT;

  // Tin hieu response cua slave
  wire [DATA_WIDTH-1:0]  PRDATA;
  wire                   PREADY;
  wire                   PSLVERR;

  // Clocking block

  // Clocking block cho driver master
  clocking master_cb @(posedge PCLK);
    default input #1step output #1;
    output PADDR;
    output PSEL;
    output PENABLE;
    output PWRITE;
    output PWDATA;
    output PSTRB;
    output PPROT;
    input  PRDATA;
    input  PREADY;
    input  PSLVERR;
  endclocking

  // Clocking block cho driver slave (VIP slave active)
  clocking slave_cb @(posedge PCLK);
    default input #1step output #1;
    input  PADDR;
    input  PSEL;
    input  PENABLE;
    input  PWRITE;
    input  PWDATA;
    input  PSTRB;
    input  PPROT;
    output PRDATA;
    output PREADY;
    output PSLVERR;
  endclocking

  // Clocking block cho monitor
  clocking monitor_cb @(posedge PCLK);
    default input #1step;
    input PADDR;
    input PSEL;
    input PENABLE;
    input PWRITE;
    input PWDATA;
    input PRDATA;
    input PREADY;
    input PSLVERR;
    input PSTRB;
    input PPROT;
  endclocking

  // Modports
  modport master_driver (
    clocking master_cb,
    input    PCLK,
    input    PRESETn
  );

  modport slave_driver (
    clocking slave_cb,
    input    PCLK,
    input    PRESETn
  );

  modport monitor (
    clocking monitor_cb,
    input    PCLK,
    input    PRESETn
  );

  // Cau hinh SVA (van giu khi co VIP_NO_SVA: checker cung dung, environment
  // va testbench ghi vao)
  //   sva_apb4               : rule chi co o APB4 (PSTRB); apb_env xoa khi la APB3
  //   sva_penable_needs_psel : bus point-to-point; xoa bit nay tren bus rieng cua tung slave
  //                            sau interconnect, noi PENABLE duoc phat toi moi slave
  //   sva_pstrb_read_zero    : PSTRB_READ_ZERO; theo chk_pstrb_read_zero cua agent
  bit sva_apb4               = 1'b1;
  bit sva_penable_needs_psel = 1'b1;
  bit sva_pstrb_read_zero    = 1'b1;

  // Bat/tat assertion cua interface: environment xoa khi has_checker = 0
  bit sva_en = 1'b1;

  // Cac assertion SVA concurrent theo giao thuc (ARM IHI 0024C)
  // Ten rule giong apb_protocol_checker nen mot vi pham duoc ca hai co che
  // bao duoi cung mot ten. Loi duoc bao qua UVM
  // (tinh vao UVM_ERROR, dung duoc lam token cho +VIP_EXPECT).
  // Compile voi +define+VIP_NO_SVA de bo chung.
`ifndef VIP_NO_SVA
  function automatic void sva_fail(string rule, string msg);
    uvm_pkg::uvm_report_error("APB_SVA", $sformatf("[%s] %s (%m)", rule, msg), uvm_pkg::UVM_NONE, `__FILE__, `__LINE__);
  endfunction

  // Rule muc khuyen nghi: UVM_WARNING tru khi bat strict mode
  // (+VIP_STRICT hoac uvm_config_db#(bit) "vip_strict")
  int unsigned sva_rec_cnt = 0;
  function automatic void sva_rec(string rule, string msg);
    bit s = $test$plusargs("VIP_STRICT");
    if (!s) void'(uvm_pkg::uvm_config_db#(bit)::get(null, "*", "vip_strict", s));
    if (s) sva_fail(rule, msg);
    else if (++sva_rec_cnt <= 5)
      uvm_pkg::uvm_report_warning("APB_SVA", $sformatf("[%s] %s (recommendation) (%m)", rule, msg), uvm_pkg::UVM_NONE, `__FILE__, `__LINE__);
  endfunction

  // Sau SETUP luon la ACCESS
  a_setup_to_access: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && !PENABLE) |=> (PSEL && PENABLE))
    else sva_fail("SETUP_TO_ACCESS", "SETUP phase not followed by ACCESS");

  // PENABLE chi bat cung PSEL
  a_penable_needs_psel: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (sva_penable_needs_psel && PENABLE) |-> PSEL)
    else sva_fail("PSEL_MINIMUM_SETUP", "PENABLE asserted without PSEL");

  // Control/data giu nguyen khi slave chen wait state
  a_stable_in_access: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && PENABLE && !PREADY) |=>
      ($stable(PADDR) && $stable(PWRITE) && $stable(PPROT) && $stable(PSTRB) &&
       (!PWRITE || $stable(PWDATA))))
    else sva_fail("PADDR_STABLE_IN_ACCESS", "PADDR/PWRITE/PPROT/PSTRB/PWDATA changed during a waited ACCESS");

  // Dia chi, write, select va du lieu ghi giu nguyen tu SETUP sang ACCESS (IHI 0024C 4.1)
  a_stable_setup_access: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && !PENABLE) ##1 (PSEL && PENABLE) |->
      ($stable(PADDR) && $stable(PWRITE) && (!PWRITE || $stable(PWDATA)) &&
       (!sva_apb4 || ($stable(PPROT) && $stable(PSTRB)))))
    else sva_fail("PADDR_STABLE_IN_ACCESS", "PADDR/PWRITE/PWDATA/PPROT/PSTRB changed from SETUP to ACCESS");

  // ACCESS dang cho phai tiep tuc toi khi co PREADY (giu PSEL va PENABLE)
  a_transfer_aborted: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && PENABLE && !PREADY) |=> (PSEL && PENABLE))
    else sva_fail("TRANSFER_ABORTED", "PSEL/PENABLE de-asserted before PREADY");

  // PENABLE ha xuong sau khi transfer xong
  a_penable_deassert: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && PENABLE && PREADY) |=> !PENABLE)
    else sva_fail("PENABLE_ONE_CYCLE", "PENABLE not de-asserted after the completed ACCESS");

  // APB4: PSTRB phai bang 0 khi doc
  a_pstrb_read_zero: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (sva_apb4 && sva_pstrb_read_zero && PSEL && !PWRITE) |-> (PSTRB == '0))
    else sva_fail("PSTRB_READ_ZERO", "PSTRB not zero during a read transfer");

  // Khong co X/Z tren control, va tren PREADY trong ACCESS
  a_no_x_psel: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    !$isunknown(PSEL))
    else sva_fail("NO_X_PSEL", "PSEL is X/Z");
  a_no_x_ctrl: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    PSEL |-> !$isunknown({PADDR, PWRITE, PENABLE}))
    else sva_fail("NO_X_PADDR", "PADDR/PWRITE/PENABLE is X/Z while PSEL=1");
  a_no_x_pprot: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (sva_apb4 && PSEL) |-> !$isunknown(PPROT))
    else sva_fail("NO_X_PPROT", "PPROT is X/Z while PSEL=1");
  a_no_x_pstrb: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (sva_apb4 && PSEL && PWRITE) |-> !$isunknown(PSTRB))
    else sva_fail("NO_X_PSTRB", "PSTRB is X/Z during a write");
  a_no_x_pready: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && PENABLE) |-> !$isunknown(PREADY))
    else sva_fail("NO_X_PREADY", "PREADY is X/Z during ACCESS");
  a_no_x_pslverr: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSEL && PENABLE && PREADY) |-> !$isunknown(PSLVERR))
    else sva_fail("NO_X_PSLVERR", "PSLVERR is X/Z at transfer completion");

  // PSLVERR chi o chu ky ACCESS ket thuc. IHI 0024: "recommended,
  // but not mandatory" -> chi warning tru khi bat strict mode (giong checker)
  a_pslverr_in_access: assert property (@(posedge PCLK) disable iff (!PRESETn || !sva_en)
    (PSLVERR === 1'b1) |-> (PSEL && PENABLE && PREADY))
    else sva_rec("PSLVERR_OUTSIDE_ACCESS", "PSLVERR high outside the completing ACCESS cycle");

  // Gia tri reset
  // gia tri reset xet tu canh thu hai cua reset (giong protocol checker)
  a_reset_psel: assert property (@(posedge PCLK) !PRESETn && $past(!PRESETn) |-> (PSEL !== 1'b1 && PENABLE !== 1'b1))
    else sva_fail("RESET_VALUES_PSEL", "PSEL/PENABLE asserted during reset");

  // Functional coverage cho cac kich ban giao thuc
  c_write:      cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) PSEL && PENABLE && PREADY && PWRITE);
  c_read:       cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) PSEL && PENABLE && PREADY && !PWRITE);
  c_wait_state: cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) PSEL && PENABLE && !PREADY);
  c_slverr:     cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) PSEL && PENABLE && PREADY && PSLVERR);
  c_sparse_wr:  cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) PSEL && PENABLE && PREADY && PWRITE && PSTRB != '1);
  c_back2back:  cover property (@(posedge PCLK) disable iff (!PRESETn || !sva_en) (PSEL && PENABLE && PREADY) ##1 (PSEL && !PENABLE));
`endif

endinterface : apb_if

`endif // APB_IF_SV
