// SoC gom ba master va bon slave: RTL mo quanh interconnect AHB cua Lattice
// (test: amba_soc_tests.sv). Cac tham so duoc dat bang -G khi quet hieu nang;
// gia tri mac dinh la cau hinh dung trong chuong 6.

`ifndef AMBA_SOC_TB_SV
`define AMBA_SOC_TB_SV

`include "axi_tb_harness.sv"

module amba_soc_tb #(
  parameter int XBAR_S_THREADS    = 2,   // S_THREADS cua axi_crossbar, so ID khac nhau dang bay tren moi cong vao
  parameter int XBAR_M_ISSUE      = 4,   // M_ISSUE cua axi_crossbar, theo tung chieu va tung cong ra
  parameter int BRIDGE_SYNC_DEPTH = 3    // so tang dong bo CDC cua ahb3lite_apb_bridge
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import amba_pkg::*;

  `include "../tests/amba_soc_tests.sv"

  logic clk, rst_n;

  // Moi bus mot interface
  axi_if cpu0    (clk, rst_n);
  axi_if cpu1    (clk, rst_n);
  axi_if axi_mem (clk, rst_n);
  axi_if axi_br  (clk, rst_n);
  ahb_if ahb_br  (clk, rst_n);
  ahb_if dma     (clk, rst_n);
  ahb_if ahb_mem (clk, rst_n);
  ahb_if ahb_m01 (clk, rst_n);
  apb_if apb_bus (clk, rst_n);
  apb_if apb_s0  (clk, rst_n);
  apb_if apb_s1  (clk, rst_n);

  // Clock 100 MHz, reset 40 ns, run_test() va timeout
  axi_tb_harness #(.RESET_NS(40)) harness (.aclk(clk), .aresetn(rst_n), .bus(cpu0));

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "cpu0_vif",    cpu0);
    uvm_config_db#(virtual axi_if)::set(null, "*", "cpu1_vif",    cpu1);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_mem_vif", axi_mem);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_br_vif",  axi_br);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_br_vif",  ahb_br);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "dma_vif",     dma);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_mem_vif", ahb_mem);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "ahb_m01_vif", ahb_m01);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_bus_vif", apb_bus);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_s0_vif",  apb_s0);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_s1_vif",  apb_s1);
  end

  // Tiem loi
  bit flt_awaddr = 0, flt_hrdata = 0, flt_psel = 0;
  initial begin
    string kind;
    if ($value$plusargs("SOC_FAULT=%s", kind)) begin
      flt_awaddr = (kind == "AWADDR");
      flt_hrdata = (kind == "HRDATA");
      flt_psel   = (kind == "PSEL");
      $display("[AMBA_SOC_TB] Fault injection enabled: %s", kind);
    end
  end

  // AXI crossbar 2x2 (S: cpu0, cpu1; M0: axi_mem, M1: axi_br)
  localparam int S_ID = 4, M_ID = 5;

  // output cua cong slave (ve phia master)
  wire [1:0]      s_awready, s_wready, s_bvalid, s_arready, s_rlast, s_rvalid;
  wire [2*S_ID-1:0] s_bid, s_rid;
  wire [3:0]      s_bresp, s_rresp;
  wire [63:0]     s_rdata;
  // output cua cong master (ve phia slave)
  wire [2*M_ID-1:0] m_awid, m_arid;
  wire [63:0]     m_awaddr, m_araddr, m_wdata;
  wire [15:0]     m_awlen, m_arlen;
  wire [5:0]      m_awsize, m_arsize, m_awprot, m_arprot;
  wire [3:0]      m_awburst, m_arburst;
  wire [1:0]      m_awlock, m_arlock, m_awvalid, m_arvalid, m_wlast, m_wvalid, m_bready, m_rready;
  wire [7:0]      m_awcache, m_arcache, m_awqos, m_arqos, m_awregion, m_arregion, m_wstrb;

  axi_crossbar #(
    .S_COUNT(2), .M_COUNT(2), .DATA_WIDTH(32), .ADDR_WIDTH(32), .STRB_WIDTH(4),
    .S_ID_WIDTH(S_ID), .M_ID_WIDTH(M_ID), .M_REGIONS(1),
    .M_BASE_ADDR({32'h8000_0000, 32'h0000_0000}),
    .M_ADDR_WIDTH({32'd16, 32'd16}),
    .S_THREADS({2{32'(XBAR_S_THREADS)}}),
    .M_ISSUE({2{32'(XBAR_M_ISSUE)}})
  ) u_xbar (
    .clk(clk), .rst(~rst_n),
    .s_axi_awid    ({cpu1.awid[S_ID-1:0], cpu0.awid[S_ID-1:0]}),
    .s_axi_awaddr  ({cpu1.awaddr, cpu0.awaddr}),
    .s_axi_awlen   ({cpu1.awlen, cpu0.awlen}),
    .s_axi_awsize  ({cpu1.awsize, cpu0.awsize}),
    .s_axi_awburst ({cpu1.awburst, cpu0.awburst}),
    .s_axi_awlock  ({cpu1.awlock, cpu0.awlock}),
    .s_axi_awcache ({cpu1.awcache, cpu0.awcache}),
    .s_axi_awprot  ({cpu1.awprot, cpu0.awprot}),
    .s_axi_awqos   ({cpu1.awqos, cpu0.awqos}),
    .s_axi_awuser  (2'b0),
    .s_axi_awvalid ({cpu1.awvalid, cpu0.awvalid}),
    .s_axi_awready (s_awready),
    .s_axi_wdata   ({cpu1.wdata, cpu0.wdata}),
    .s_axi_wstrb   ({cpu1.wstrb, cpu0.wstrb}),
    .s_axi_wlast   ({cpu1.wlast, cpu0.wlast}),
    .s_axi_wuser   (2'b0),
    .s_axi_wvalid  ({cpu1.wvalid, cpu0.wvalid}),
    .s_axi_wready  (s_wready),
    .s_axi_bid     (s_bid),
    .s_axi_bresp   (s_bresp),
    .s_axi_buser   (),
    .s_axi_bvalid  (s_bvalid),
    .s_axi_bready  ({cpu1.bready, cpu0.bready}),
    .s_axi_arid    ({cpu1.arid[S_ID-1:0], cpu0.arid[S_ID-1:0]}),
    .s_axi_araddr  ({cpu1.araddr, cpu0.araddr}),
    .s_axi_arlen   ({cpu1.arlen, cpu0.arlen}),
    .s_axi_arsize  ({cpu1.arsize, cpu0.arsize}),
    .s_axi_arburst ({cpu1.arburst, cpu0.arburst}),
    .s_axi_arlock  ({cpu1.arlock, cpu0.arlock}),
    .s_axi_arcache ({cpu1.arcache, cpu0.arcache}),
    .s_axi_arprot  ({cpu1.arprot, cpu0.arprot}),
    .s_axi_arqos   ({cpu1.arqos, cpu0.arqos}),
    .s_axi_aruser  (2'b0),
    .s_axi_arvalid ({cpu1.arvalid, cpu0.arvalid}),
    .s_axi_arready (s_arready),
    .s_axi_rid     (s_rid),
    .s_axi_rdata   (s_rdata),
    .s_axi_rresp   (s_rresp),
    .s_axi_rlast   (s_rlast),
    .s_axi_ruser   (),
    .s_axi_rvalid  (s_rvalid),
    .s_axi_rready  ({cpu1.rready, cpu0.rready}),

    .m_axi_awid     (m_awid),
    .m_axi_awaddr   (m_awaddr),
    .m_axi_awlen    (m_awlen),
    .m_axi_awsize   (m_awsize),
    .m_axi_awburst  (m_awburst),
    .m_axi_awlock   (m_awlock),
    .m_axi_awcache  (m_awcache),
    .m_axi_awprot   (m_awprot),
    .m_axi_awqos    (m_awqos),
    .m_axi_awregion (m_awregion),
    .m_axi_awuser   (),
    .m_axi_awvalid  (m_awvalid),
    .m_axi_awready  ({axi_br.awready, axi_mem.awready}),
    .m_axi_wdata    (m_wdata),
    .m_axi_wstrb    (m_wstrb),
    .m_axi_wlast    (m_wlast),
    .m_axi_wuser    (),
    .m_axi_wvalid   (m_wvalid),
    .m_axi_wready   ({axi_br.wready, axi_mem.wready}),
    .m_axi_bid      ({axi_br.bid[M_ID-1:0], axi_mem.bid[M_ID-1:0]}),
    .m_axi_bresp    ({axi_br.bresp, axi_mem.bresp}),
    .m_axi_buser    (2'b0),
    .m_axi_bvalid   ({axi_br.bvalid, axi_mem.bvalid}),
    .m_axi_bready   (m_bready),
    .m_axi_arid     (m_arid),
    .m_axi_araddr   (m_araddr),
    .m_axi_arlen    (m_arlen),
    .m_axi_arsize   (m_arsize),
    .m_axi_arburst  (m_arburst),
    .m_axi_arlock   (m_arlock),
    .m_axi_arcache  (m_arcache),
    .m_axi_arprot   (m_arprot),
    .m_axi_arqos    (m_arqos),
    .m_axi_arregion (m_arregion),
    .m_axi_aruser   (),
    .m_axi_arvalid  (m_arvalid),
    .m_axi_arready  ({axi_br.arready, axi_mem.arready}),
    .m_axi_rid      ({axi_br.rid[M_ID-1:0], axi_mem.rid[M_ID-1:0]}),
    .m_axi_rdata    ({axi_br.rdata, axi_mem.rdata}),
    .m_axi_rresp    ({axi_br.rresp, axi_mem.rresp}),
    .m_axi_rlast    ({axi_br.rlast, axi_mem.rlast}),
    .m_axi_ruser    (2'b0),
    .m_axi_rvalid   ({axi_br.rvalid, axi_mem.rvalid}),
    .m_axi_rready   (m_rready)
  );

  // cong slave cua crossbar -> master (ID mo rong bit 0 len do rong interface)
  assign cpu0.awready = s_awready[0];          assign cpu1.awready = s_awready[1];
  assign cpu0.wready  = s_wready[0];           assign cpu1.wready  = s_wready[1];
  assign cpu0.bid     = s_bid[S_ID-1:0];       assign cpu1.bid     = s_bid[2*S_ID-1:S_ID];
  assign cpu0.bresp   = s_bresp[1:0];          assign cpu1.bresp   = s_bresp[3:2];
  assign cpu0.bvalid  = s_bvalid[0];           assign cpu1.bvalid  = s_bvalid[1];
  assign cpu0.buser   = '0;                    assign cpu1.buser   = '0;
  assign cpu0.arready = s_arready[0];          assign cpu1.arready = s_arready[1];
  assign cpu0.rid     = s_rid[S_ID-1:0];       assign cpu1.rid     = s_rid[2*S_ID-1:S_ID];
  assign cpu0.rdata   = s_rdata[31:0];         assign cpu1.rdata   = s_rdata[63:32];
  assign cpu0.rresp   = s_rresp[1:0];          assign cpu1.rresp   = s_rresp[3:2];
  assign cpu0.rlast   = s_rlast[0];            assign cpu1.rlast   = s_rlast[1];
  assign cpu0.rvalid  = s_rvalid[0];           assign cpu1.rvalid  = s_rvalid[1];
  assign cpu0.ruser   = '0;                    assign cpu1.ruser   = '0;

  // cong master 0 cua crossbar -> axi_mem (diem tiem loi AWADDR)
  assign axi_mem.awid     = m_awid[M_ID-1:0];
  assign axi_mem.awaddr   = m_awaddr[31:0] ^ (flt_awaddr ? 32'h1_0000 : 32'h0);
  assign axi_mem.awlen    = m_awlen[7:0];
  assign axi_mem.awsize   = m_awsize[2:0];
  assign axi_mem.awburst  = m_awburst[1:0];
  assign axi_mem.awlock   = m_awlock[0];
  assign axi_mem.awcache  = m_awcache[3:0];
  assign axi_mem.awprot   = m_awprot[2:0];
  assign axi_mem.awqos    = m_awqos[3:0];
  assign axi_mem.awregion = m_awregion[3:0];
  assign axi_mem.awuser   = '0;
  assign axi_mem.awvalid  = m_awvalid[0];
  assign axi_mem.wdata    = m_wdata[31:0];
  assign axi_mem.wstrb    = m_wstrb[3:0];
  assign axi_mem.wlast    = m_wlast[0];
  assign axi_mem.wvalid   = m_wvalid[0];
  assign axi_mem.wuser    = '0;
  assign axi_mem.bready   = m_bready[0];
  assign axi_mem.arid     = m_arid[M_ID-1:0];
  assign axi_mem.araddr   = m_araddr[31:0];
  assign axi_mem.arlen    = m_arlen[7:0];
  assign axi_mem.arsize   = m_arsize[2:0];
  assign axi_mem.arburst  = m_arburst[1:0];
  assign axi_mem.arlock   = m_arlock[0];
  assign axi_mem.arcache  = m_arcache[3:0];
  assign axi_mem.arprot   = m_arprot[2:0];
  assign axi_mem.arqos    = m_arqos[3:0];
  assign axi_mem.arregion = m_arregion[3:0];
  assign axi_mem.aruser   = '0;
  assign axi_mem.arvalid  = m_arvalid[0];
  assign axi_mem.rready   = m_rready[0];

  // cong master 1 cua crossbar -> axi_br (phia AXI cua bridge AXI->AHB)
  assign axi_br.awid     = m_awid[2*M_ID-1:M_ID];
  assign axi_br.awaddr   = m_awaddr[63:32];
  assign axi_br.awlen    = m_awlen[15:8];
  assign axi_br.awsize   = m_awsize[5:3];
  assign axi_br.awburst  = m_awburst[3:2];
  assign axi_br.awlock   = m_awlock[1];
  assign axi_br.awcache  = m_awcache[7:4];
  assign axi_br.awprot   = m_awprot[5:3];
  assign axi_br.awqos    = m_awqos[7:4];
  assign axi_br.awregion = m_awregion[7:4];
  assign axi_br.awuser   = '0;
  assign axi_br.awvalid  = m_awvalid[1];
  assign axi_br.wdata    = m_wdata[63:32];
  assign axi_br.wstrb    = m_wstrb[7:4];
  assign axi_br.wlast    = m_wlast[1];
  assign axi_br.wvalid   = m_wvalid[1];
  assign axi_br.wuser    = '0;
  assign axi_br.bready   = m_bready[1];
  assign axi_br.arid     = m_arid[2*M_ID-1:M_ID];
  assign axi_br.araddr   = m_araddr[63:32];
  assign axi_br.arlen    = m_arlen[15:8];
  assign axi_br.arsize   = m_arsize[5:3];
  assign axi_br.arburst  = m_arburst[3:2];
  assign axi_br.arlock   = m_arlock[1];
  assign axi_br.arcache  = m_arcache[7:4];
  assign axi_br.arprot   = m_arprot[5:3];
  assign axi_br.arqos    = m_arqos[7:4];
  assign axi_br.arregion = m_arregion[7:4];
  assign axi_br.aruser   = '0;
  assign axi_br.arvalid  = m_arvalid[1];
  assign axi_br.rready   = m_rready[1];

  // Bridge AXI->AHB (KasuganoSoraaa, co phan noi lane): axi_br -> ahb_br
  wire [M_ID-1:0] br_bid, br_rid;
  wire            s00_hreadyout, s00_hresp;
  wire [31:0]     s00_hrdata;

  axi2ahb_kasugano_wrap #(.ID_WIDTH(M_ID)) u_axi2ahb (
    .clk(clk), .rst_n(rst_n),
    .awid(axi_br.awid[M_ID-1:0]), .awaddr(axi_br.awaddr), .awlen(axi_br.awlen), .awsize(axi_br.awsize),
    .awburst(axi_br.awburst), .awvalid(axi_br.awvalid), .awready(axi_br.awready),
    .wdata(axi_br.wdata), .wstrb(axi_br.wstrb), .wlast(axi_br.wlast), .wvalid(axi_br.wvalid), .wready(axi_br.wready),
    .bid(br_bid), .bresp(axi_br.bresp), .bvalid(axi_br.bvalid), .bready(axi_br.bready),
    .arid(axi_br.arid[M_ID-1:0]), .araddr(axi_br.araddr), .arlen(axi_br.arlen), .arsize(axi_br.arsize),
    .arburst(axi_br.arburst), .arvalid(axi_br.arvalid), .arready(axi_br.arready),
    .rid(br_rid), .rdata(axi_br.rdata), .rresp(axi_br.rresp), .rlast(axi_br.rlast), .rvalid(axi_br.rvalid),
    .rready(axi_br.rready),
    .haddr(ahb_br.HADDR), .htrans(ahb_br.HTRANS), .hwrite(ahb_br.HWRITE), .hsize(ahb_br.HSIZE),
    .hburst(ahb_br.HBURST), .hprot(ahb_br.HPROT), .hmastlock(ahb_br.HMASTLOCK), .hwdata(ahb_br.HWDATA),
    .hrdata(s00_hrdata), .hready(s00_hreadyout), .hresp(s00_hresp)
  );
  assign axi_br.bid   = br_bid;
  assign axi_br.rid   = br_rid;
  assign axi_br.buser = '0;
  assign axi_br.ruser = '0;
  assign ahb_br.HRDATA = s00_hrdata;
  assign ahb_br.HREADY = s00_hreadyout;
  assign ahb_br.HRESP  = s00_hresp;

  // ahb_inter 2x2 (Lattice): S00 <- ahb_br (dia chi AHB = 16 bit thap cua
  // dia chi AXI), S01 <- dma; M00 -> ahb_mem, M01 -> ahb_m01
  wire        s01_hreadyout, s01_hresp;
  wire [31:0] s01_hrdata;
  wire        m00_hsel, m01_hsel;
  wire [1:0]  m00_htrans, m01_htrans;
  wire [31:0] m00_hrdata_ic = ahb_mem.HRDATA ^ (flt_hrdata ? 32'h1 : 32'h0);   // diem tiem loi HRDATA
  wire [31:0] m01_hrdata;
  wire        m01_hreadyout, m01_hresp;
  // ahbl_mXX_hready_mstr_o: input HREADY cua slave sau cong master XX
  // (HREADY cua bus master dang duoc grant tren cong do); HREADYOUT cua
  // slave quay ve qua ahbl_mXX_hready_mstr_i
  wire        m00_hready, m01_hready;

  assign dma.HRDATA = s01_hrdata;
  assign dma.HREADY = s01_hreadyout;
  assign dma.HRESP  = s01_hresp;

  ahb_inter u_ahb_ic (
    .ahbl_hclk_i    (clk),
    .ahbl_hresetn_i (rst_n),

    .ahbl_s00_hsel_slv_i      (1'b1),
    .ahbl_s00_haddr_slv_i     ({16'h0, ahb_br.HADDR[15:0]}),
    .ahbl_s00_hburst_slv_i    (ahb_br.HBURST),
    .ahbl_s00_hsize_slv_i     (ahb_br.HSIZE),
    .ahbl_s00_hmastlock_slv_i (ahb_br.HMASTLOCK),
    .ahbl_s00_hprot_slv_i     (ahb_br.HPROT),
    .ahbl_s00_htrans_slv_i    (ahb_br.HTRANS),
    .ahbl_s00_hwdata_slv_i    (ahb_br.HWDATA),
    .ahbl_s00_hwrite_slv_i    (ahb_br.HWRITE),
    .ahbl_s00_hready_slv_i    (s00_hreadyout),
    .ahbl_s00_hreadyout_slv_o (s00_hreadyout),
    .ahbl_s00_hresp_slv_o     (s00_hresp),
    .ahbl_s00_hrdata_slv_o    (s00_hrdata),

    .ahbl_s01_hsel_slv_i      (1'b1),
    .ahbl_s01_haddr_slv_i     (dma.HADDR),
    .ahbl_s01_hburst_slv_i    (dma.HBURST),
    .ahbl_s01_hsize_slv_i     (dma.HSIZE),
    .ahbl_s01_hmastlock_slv_i (dma.HMASTLOCK),
    .ahbl_s01_hprot_slv_i     (dma.HPROT),
    .ahbl_s01_htrans_slv_i    (dma.HTRANS),
    .ahbl_s01_hwdata_slv_i    (dma.HWDATA),
    .ahbl_s01_hwrite_slv_i    (dma.HWRITE),
    .ahbl_s01_hready_slv_i    (s01_hreadyout),
    .ahbl_s01_hreadyout_slv_o (s01_hreadyout),
    .ahbl_s01_hresp_slv_o     (s01_hresp),
    .ahbl_s01_hrdata_slv_o    (s01_hrdata),

    .ahbl_m00_hsel_mstr_o      (m00_hsel),
    .ahbl_m00_haddr_mstr_o     (ahb_mem.HADDR),
    .ahbl_m00_hburst_mstr_o    (ahb_mem.HBURST),
    .ahbl_m00_hsize_mstr_o     (ahb_mem.HSIZE),
    .ahbl_m00_hmastlock_mstr_o (ahb_mem.HMASTLOCK),
    .ahbl_m00_hprot_mstr_o     (ahb_mem.HPROT),
    .ahbl_m00_htrans_mstr_o    (m00_htrans),
    .ahbl_m00_hwdata_mstr_o    (ahb_mem.HWDATA),
    .ahbl_m00_hwrite_mstr_o    (ahb_mem.HWRITE),
    .ahbl_m00_hready_mstr_o    (m00_hready),
    .ahbl_m00_hready_mstr_i    (ahb_mem.HREADYOUT),
    .ahbl_m00_hresp_mstr_i     (ahb_mem.HRESP),
    .ahbl_m00_hrdata_mstr_i    (m00_hrdata_ic),

    .ahbl_m01_hsel_mstr_o      (m01_hsel),
    .ahbl_m01_haddr_mstr_o     (ahb_m01.HADDR),
    .ahbl_m01_hburst_mstr_o    (ahb_m01.HBURST),
    .ahbl_m01_hsize_mstr_o     (ahb_m01.HSIZE),
    .ahbl_m01_hmastlock_mstr_o (ahb_m01.HMASTLOCK),
    .ahbl_m01_hprot_mstr_o     (ahb_m01.HPROT),
    .ahbl_m01_htrans_mstr_o    (m01_htrans),
    .ahbl_m01_hwdata_mstr_o    (ahb_m01.HWDATA),
    .ahbl_m01_hwrite_mstr_o    (ahb_m01.HWRITE),
    .ahbl_m01_hready_mstr_o    (m01_hready),
    .ahbl_m01_hready_mstr_i    (m01_hreadyout),
    .ahbl_m01_hresp_mstr_i     (m01_hresp),
    .ahbl_m01_hrdata_mstr_i    (m01_hrdata)
  );
  // Bus M00: VIP slave memory, HREADY do interconnect lai
  initial ahb_mem.hready_from_slave = 0;
  assign ahb_mem.HSEL   = m00_hsel;
  assign ahb_mem.HTRANS = m00_htrans;
  assign ahb_mem.HREADY = m00_hready;

  // Bus M01: bridge AHB->APB, HREADY do interconnect lai
  initial ahb_m01.hready_from_slave = 0;
  assign ahb_m01.HSEL      = m01_hsel;
  assign ahb_m01.HTRANS    = m01_htrans;
  assign ahb_m01.HREADY    = m01_hready;
  assign ahb_m01.HREADYOUT = m01_hreadyout;
  assign ahb_m01.HRESP     = m01_hresp;
  assign ahb_m01.HRDATA    = m01_hrdata;

  // Bridge AHB->APB (ahb3lite_apb_bridge cua Roa Logic): ahb_m01 -> apb_bus
  ahb3lite_apb_bridge #(.HADDR_SIZE(32), .HDATA_SIZE(32), .PADDR_SIZE(32), .PDATA_SIZE(32), .SYNC_DEPTH(BRIDGE_SYNC_DEPTH)) u_ahb2apb (
    .HRESETn(rst_n), .HCLK(clk),
    .HSEL(m01_hsel), .HADDR(ahb_m01.HADDR), .HWDATA(ahb_m01.HWDATA), .HRDATA(m01_hrdata),
    .HWRITE(ahb_m01.HWRITE), .HSIZE(ahb_m01.HSIZE), .HBURST(ahb_m01.HBURST), .HPROT(ahb_m01.HPROT),
    .HTRANS(m01_htrans), .HMASTLOCK(ahb_m01.HMASTLOCK), .HREADYOUT(m01_hreadyout), .HREADY(m01_hready),
    .HRESP(m01_hresp),
    .PRESETn(rst_n), .PCLK(clk),
    .PSEL(apb_bus.PSEL), .PENABLE(apb_bus.PENABLE), .PPROT(apb_bus.PPROT), .PWRITE(apb_bus.PWRITE),
    .PSTRB(apb_bus.PSTRB), .PADDR(apb_bus.PADDR), .PWDATA(apb_bus.PWDATA),
    .PRDATA(apb_bus.PRDATA), .PREADY(apb_bus.PREADY), .PSLVERR(apb_bus.PSLVERR)
  );

  // apb_mux (Roa Logic): apb_s0 o 0x2000-0x21FF, apb_s1 o 0x2200-0x23FF
  logic [31:0] slv_addr [2];
  logic [31:0] slv_mask [2];
  wire         slv_psel    [2];
  wire  [31:0] slv_prdata  [2];
  wire         slv_pready  [2];
  wire         slv_pslverr [2];
  initial begin
    slv_addr[0] = 32'h0000_2000;  slv_mask[0] = 32'hFFFF_FE00;
    slv_addr[1] = 32'h0000_2200;  slv_mask[1] = 32'hFFFF_FE00;
  end

  apb_mux #(.PADDR_SIZE(32), .PDATA_SIZE(32), .SLAVES(2)) u_apb_mux (
    .PRESETn(rst_n), .PCLK(clk),
    .MST_PSEL(apb_bus.PSEL), .MST_PADDR(apb_bus.PADDR),
    .MST_PRDATA(apb_bus.PRDATA), .MST_PREADY(apb_bus.PREADY), .MST_PSLVERR(apb_bus.PSLVERR),
    .slv_addr(slv_addr), .slv_mask(slv_mask),
    .SLV_PSEL(slv_psel), .SLV_PRDATA(slv_prdata), .SLV_PREADY(slv_pready), .SLV_PSLVERR(slv_pslverr)
  );

  // hai bus APB slave dung chung tin hieu cua master, moi bus co PSEL rieng;
  // slave chi thay PENABLE khi no dang duoc chon (luc do interface cua tung
  // slave la mot bus APB day du cho checker va monitor cua no)
  assign apb_s0.PADDR = apb_bus.PADDR;     assign apb_s1.PADDR = apb_bus.PADDR;
  assign apb_s0.PWRITE = apb_bus.PWRITE;   assign apb_s1.PWRITE = apb_bus.PWRITE;
  // diem tiem loi PSEL: apb_s1 cung bi chon khi co transfer toi apb_s0 (loi decoder)
  wire s1_psel = slv_psel[1] | (flt_psel & slv_psel[0]);
  assign apb_s0.PENABLE = apb_bus.PENABLE & slv_psel[0];
  assign apb_s1.PENABLE = apb_bus.PENABLE & s1_psel;
  assign apb_s0.PWDATA = apb_bus.PWDATA;   assign apb_s1.PWDATA = apb_bus.PWDATA;
  assign apb_s0.PSTRB = apb_bus.PSTRB;     assign apb_s1.PSTRB = apb_bus.PSTRB;
  assign apb_s0.PPROT = apb_bus.PPROT;     assign apb_s1.PPROT = apb_bus.PPROT;
  assign apb_s0.PSEL = slv_psel[0];        assign apb_s1.PSEL = s1_psel;
  assign slv_prdata[0] = apb_s0.PRDATA;    assign slv_prdata[1] = apb_s1.PRDATA;
  assign slv_pready[0] = apb_s0.PREADY;    assign slv_pready[1] = apb_s1.PREADY;
  assign slv_pslverr[0] = apb_s0.PSLVERR;  assign slv_pslverr[1] = apb_s1.PSLVERR;

  // apb_s1: bo nho RTL (apb_s0 do VIP slave APB tra loi)
  apb_mem_slave #(.MEM_DEPTH(4096)) u_apb_mem (
    .clk(clk), .rst_n(rst_n),
    .paddr(apb_s1.PADDR), .psel(apb_s1.PSEL), .penable(apb_s1.PENABLE), .pwrite(apb_s1.PWRITE),
    .pwdata(apb_s1.PWDATA), .pstrb(apb_s1.PSTRB),
    .prdata(apb_s1.PRDATA), .pready(apb_s1.PREADY), .pslverr(apb_s1.PSLVERR)
  );

endmodule : amba_soc_tb

`endif // AMBA_SOC_TB_SV
