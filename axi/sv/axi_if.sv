`ifndef AXI_IF_SV
`define AXI_IF_SV

`ifndef AXI_IF_DATA_WIDTH
  `define AXI_IF_DATA_WIDTH 32
`endif

interface axi_if #(
  parameter int AXI_ID_WIDTH   = 8,   // = AXI_MAX_ID_WIDTH; du rong cho ID da duoc interconnect mo rong
  parameter int AXI_ADDR_WIDTH = 32,
  parameter int AXI_DATA_WIDTH = `AXI_IF_DATA_WIDTH,
  parameter int AXI_PROT_WIDTH = 3,
  parameter int AXI_USER_WIDTH = 1
) (input logic aclk, input logic aresetn);

  // Tin hieu bus la net, giong apb_if va ahb_if: RTL lai bang continuous
  // assignment, driver cua VIP lai qua cac clocking block ben duoi.

  // Kenh dia chi ghi (AW)
  wire  [AXI_ID_WIDTH-1:0]     awid;
  wire  [AXI_ADDR_WIDTH-1:0]   awaddr;
  wire  [7:0]                  awlen;
  wire  [2:0]                  awsize;
  wire  [1:0]                  awburst;
  wire                         awlock;
  wire  [3:0]                  awcache;
  wire  [AXI_PROT_WIDTH-1:0]   awprot;
  wire  [3:0]                  awqos;
  wire  [3:0]                  awregion;
  wire  [AXI_USER_WIDTH-1:0]   awuser;
  wire                         awvalid;
  wire                         awready;

  // Kenh du lieu ghi (W)
  wire  [AXI_DATA_WIDTH-1:0]     wdata;
  wire  [(AXI_DATA_WIDTH/8)-1:0] wstrb;
  wire  [AXI_USER_WIDTH-1:0]     wuser;
  wire                           wlast;
  wire                           wvalid;
  wire                           wready;

  // Kenh response ghi (B)
  wire  [AXI_ID_WIDTH-1:0]   bid;
  wire  [1:0]                bresp;
  wire  [AXI_USER_WIDTH-1:0] buser;
  wire                       bvalid;
  wire                       bready;

  // Kenh dia chi doc (AR)
  wire  [AXI_ID_WIDTH-1:0]     arid;
  wire  [AXI_ADDR_WIDTH-1:0]   araddr;
  wire  [7:0]                  arlen;
  wire  [2:0]                  arsize;
  wire  [1:0]                  arburst;
  wire                         arlock;
  wire  [3:0]                  arcache;
  wire  [AXI_PROT_WIDTH-1:0]   arprot;
  wire  [3:0]                  arqos;
  wire  [3:0]                  arregion;
  wire  [AXI_USER_WIDTH-1:0]   aruser;
  wire                         arvalid;
  wire                         arready;

  // Kenh du lieu doc (R)
  wire  [AXI_ID_WIDTH-1:0]   rid;
  wire  [AXI_DATA_WIDTH-1:0] rdata;
  wire  [1:0]                rresp;
  wire  [AXI_USER_WIDTH-1:0] ruser;
  wire                       rlast;
  wire                       rvalid;
  wire                       rready;

  // Clocking block cho driver master
  clocking master_cb @(posedge aclk);
    default input #1step output #1;
    output awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awuser, awvalid;
    input  awready;
    output wdata, wstrb, wuser, wlast, wvalid;
    input  wready;
    input  bid, bresp, buser, bvalid;
    output bready;
    output arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, aruser, arvalid;
    input  arready;
    input  rid, rdata, rresp, ruser, rlast, rvalid;
    output rready;
  endclocking

  // Clocking block cho driver slave (slave active)
  clocking slave_cb @(posedge aclk);
    default input #1step output #1;
    input  awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awuser, awvalid;
    output awready;
    input  wdata, wstrb, wuser, wlast, wvalid;
    output wready;
    output bid, bresp, buser, bvalid;
    input  bready;
    input  arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, aruser, arvalid;
    output arready;
    output rid, rdata, rresp, ruser, rlast, rvalid;
    input  rready;
  endclocking

  // Clocking block cua monitor
  clocking monitor_cb @(posedge aclk);
    default input #1step;
    input awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awuser, awvalid, awready;
    input wdata, wstrb, wuser, wlast, wvalid, wready;
    input bid, bresp, buser, bvalid, bready;
    input arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, aruser, arvalid, arready;
    input rid, rdata, rresp, ruser, rlast, rvalid, rready;
  endclocking

  modport master_driver(clocking master_cb, input aclk, aresetn);
  modport slave_driver(clocking slave_cb, input aclk, aresetn);
  modport monitor(clocking monitor_cb, input aclk, aresetn);

  // Bat/tat assertion cua interface: environment xoa khi has_checker = 0
  bit sva_en = 1'b1;

  // Cac assertion SVA concurrent theo giao thuc (ARM IHI 0022E)
  // Ten rule giong axi_protocol_checker. Loi duoc bao qua UVM
  // (UVM_ERROR, dung duoc lam token cho +VIP_EXPECT).
  // Compile voi +define+VIP_NO_SVA de bo chung.
`ifndef VIP_NO_SVA
  function automatic void sva_fail(string rule, string msg);
    uvm_pkg::uvm_report_error("AXI_SVA", $sformatf("[%s] %s (%m)", rule, msg), uvm_pkg::UVM_NONE, `__FILE__, `__LINE__);
  endfunction

  // VALID phai giu, payload on dinh cho toi handshake (A3.2.1)
  a_aw_stable: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (awvalid && !awready) |=> (awvalid && $stable(awaddr) && $stable(awlen) && $stable(awsize) && $stable(awburst)))
    else sva_fail("AW_STABLE", "AWVALID dropped or AW payload changed before AWREADY");
  a_w_stable: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (wvalid && !wready) |=> (wvalid && $stable(wdata) && $stable(wstrb) && $stable(wlast)))
    else sva_fail("W_STABLE", "WVALID dropped or W payload changed before WREADY");
  a_b_stable: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (bvalid && !bready) |=> (bvalid && $stable(bresp)))
    else sva_fail("B_STABLE", "BVALID dropped or BRESP changed before BREADY");
  a_ar_stable: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (arvalid && !arready) |=> (arvalid && $stable(araddr) && $stable(arlen) && $stable(arsize) && $stable(arburst)))
    else sva_fail("AR_STABLE", "ARVALID dropped or AR payload changed before ARREADY");
  a_r_stable: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (rvalid && !rready) |=> (rvalid && $stable(rdata) && $stable(rresp) && $stable(rlast)))
    else sva_fail("R_STABLE", "RVALID dropped or R payload changed before RREADY");

  // Thuoc tinh burst (A3.4)
  a_aw_rsvd_burst: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    awvalid |-> (awburst != 2'b11))
    else sva_fail("AW_NO_RSVD_BURST", "AWBURST=2'b11 is reserved");
  a_ar_rsvd_burst: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    arvalid |-> (arburst != 2'b11))
    else sva_fail("AR_NO_RSVD_BURST", "ARBURST=2'b11 is reserved");
  a_aw_wrap_len: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (awvalid && awburst == 2'b10) |-> (awlen inside {8'd1, 8'd3, 8'd7, 8'd15}))
    else sva_fail("AW_WRAP_LEN", "WRAP burst length must be 2/4/8/16");
  a_ar_wrap_len: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (arvalid && arburst == 2'b10) |-> (arlen inside {8'd1, 8'd3, 8'd7, 8'd15}))
    else sva_fail("AR_WRAP_LEN", "WRAP burst length must be 2/4/8/16");
  a_aw_4kb: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (awvalid && awburst == 2'b01) |->
      (((awaddr & ~((1 << awsize) - 1)) & 32'hFFF) + ((awlen + 1) << awsize) <= 4096))
    else sva_fail("AW_4KB", "INCR write burst crosses a 4KB boundary");
  a_ar_4kb: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (arvalid && arburst == 2'b01) |->
      (((araddr & ~((1 << arsize) - 1)) & 32'hFFF) + ((arlen + 1) << arsize) <= 4096))
    else sva_fail("AR_4KB", "INCR read burst crosses a 4KB boundary");

  // AxCACHE: Non-modifiable thi phai Non-cacheable (A4.4, ma reserved)
  a_aw_cache_rsvd: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (awvalid && !$isunknown(awcache)) |-> (awcache[1] || awcache[3:2] == 2'b00))
    else sva_fail("AW_CACHE_RSVD", "AWCACHE uses a reserved encoding");
  a_ar_cache_rsvd: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    (arvalid && !$isunknown(arcache)) |-> (arcache[1] || arcache[3:2] == 2'b00))
    else sva_fail("AR_CACHE_RSVD", "ARCACHE uses a reserved encoding");

  // Tin hieu READY khong bao gio X/Z sau reset
  a_no_x_ready: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    !$isunknown({awready, wready, bready, arready, rready}))
    else sva_fail("NO_X_READY", "A READY signal is X/Z");

  // VALID thap trong reset (A3.1.2)
  // gia tri reset xet tu canh thu hai cua reset (giong protocol checker)
  a_reset_valid: assert property (@(posedge aclk) !aresetn && $past(!aresetn) |->
      (awvalid !== 1'b1 && wvalid !== 1'b1 && arvalid !== 1'b1 && bvalid !== 1'b1 && rvalid !== 1'b1))
    else sva_fail("AXI_ERRM_AWVALID_RESET", "A VALID signal is high during reset");

  // Khong X/Z tren VALID cua master
  a_no_x_valid: assert property (@(posedge aclk) disable iff (!aresetn || !sva_en)
    !$isunknown({awvalid, wvalid, arvalid}))
    else sva_fail("NO_X_VALID", "AWVALID/WVALID/ARVALID is X/Z");

  // Functional coverage cho cac kich ban giao thuc
  c_aw_backpressure: cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) awvalid && !awready);
  c_w_backpressure:  cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) wvalid && !wready);
  c_b_backpressure:  cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) bvalid && !bready);
  c_r_backpressure:  cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) rvalid && !rready);
  c_wrap_burst:      cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) awvalid && awready && awburst == 2'b10);
  c_fixed_burst:     cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) awvalid && awready && awburst == 2'b00);
  c_narrow_write:    cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) awvalid && awready && awsize < 3'd2);
  c_exclusive:       cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) arvalid && arready && arlock);
  c_slverr:          cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) bvalid && bready && bresp == 2'b10);
  c_concurrent_rw:   cover property (@(posedge aclk) disable iff (!aresetn || !sva_en) (wvalid && wready) && (rvalid && rready));
`endif

endinterface : axi_if
`endif
