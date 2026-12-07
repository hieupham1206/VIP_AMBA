// Chuoi bridge: AXI master, bridge AXI->AHB, bridge AHB->APB, bo nho APB.

`ifndef AMBA_TB_TOP_SV
`define AMBA_TB_TOP_SV

`include "axi_tb_harness.sv"

module amba_tb_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import amba_pkg::*;

  // Cac test duoc include o muc tb_top (ngoai package)
  `include "../tests/amba_system_test.sv"

  logic clk;
  logic rst_n;

  // Clock 100 MHz, reset 40 ns, run_test() va timeout: axi_tb_harness
  axi_if vif_axi(clk, rst_n);
  axi_tb_harness #(.RESET_NS(40)) harness (.aclk(clk), .aresetn(rst_n), .bus(vif_axi));
  ahb_if vif_ahb(clk, rst_n);
  apb_if vif_apb(clk, rst_n);

  // Tiem loi, +AMBA_FAULT=<kind>
  //   PSTRB  : mat strobe cua byte lane 0 giua bridge APB va bo nho
  //   PWDATA : dao bit 0 cua du lieu ghi giua bridge APB va bo nho
  //   HRESP  : giau response ERROR cua AHB khoi bridge AXI->AHB
  // Monitor cua VIP quan sat output cua bridge, nen chi co cac kiem tra
  // dau-cuoi (noi dung bo nho / truyen response) moi phat hien duoc loi.
  bit flt_pstrb = 0, flt_pwdata = 0, flt_hresp = 0;
  initial begin
    string kind;
    if ($value$plusargs("AMBA_FAULT=%s", kind)) begin
      flt_pstrb  = (kind == "PSTRB");
      flt_pwdata = (kind == "PWDATA");
      flt_hresp  = (kind == "HRESP");
      $display("[AMBA_TB] Fault injection enabled: %s", kind);
    end
  end
  wire [3:0]  mem_pstrb  = flt_pstrb  ? (vif_apb.PSTRB & 4'b1110) : vif_apb.PSTRB;
  wire [31:0] mem_pwdata = flt_pwdata ? (vif_apb.PWDATA ^ 32'h1)  : vif_apb.PWDATA;
  wire        br_hresp   = flt_hresp  ? 1'b0 : vif_ahb.HRESP;

  // AXI -> AHB (KasuganoSoraaa)
  wire [3:0] dut_bid, dut_rid;
  axi2ahb_kasugano_wrap #(.ID_WIDTH(4)) u_axi2ahb (
    .clk(clk), .rst_n(rst_n),
    .awid(vif_axi.awid[3:0]), .awaddr(vif_axi.awaddr), .awlen(vif_axi.awlen), .awsize(vif_axi.awsize),
    .awburst(vif_axi.awburst), .awvalid(vif_axi.awvalid), .awready(vif_axi.awready),
    .wdata(vif_axi.wdata), .wstrb(vif_axi.wstrb), .wlast(vif_axi.wlast), .wvalid(vif_axi.wvalid), .wready(vif_axi.wready),
    .bid(dut_bid), .bresp(vif_axi.bresp), .bvalid(vif_axi.bvalid), .bready(vif_axi.bready),
    .arid(vif_axi.arid[3:0]), .araddr(vif_axi.araddr), .arlen(vif_axi.arlen), .arsize(vif_axi.arsize),
    .arburst(vif_axi.arburst), .arvalid(vif_axi.arvalid), .arready(vif_axi.arready),
    .rid(dut_rid), .rdata(vif_axi.rdata), .rresp(vif_axi.rresp), .rlast(vif_axi.rlast), .rvalid(vif_axi.rvalid),
    .rready(vif_axi.rready),
    .haddr(vif_ahb.HADDR), .htrans(vif_ahb.HTRANS), .hwrite(vif_ahb.HWRITE), .hsize(vif_ahb.HSIZE),
    .hburst(vif_ahb.HBURST), .hprot(vif_ahb.HPROT), .hmastlock(vif_ahb.HMASTLOCK), .hwdata(vif_ahb.HWDATA),
    .hrdata(vif_ahb.HRDATA), .hready(vif_ahb.HREADY), .hresp(br_hresp)
  );
  assign vif_axi.bid   = {4'h0, dut_bid};
  assign vif_axi.rid   = {4'h0, dut_rid};
  assign vif_axi.buser = '0;
  assign vif_axi.ruser = '0;

  // AHB -> APB (ahb3lite_apb_bridge cua Roa Logic), slave duy nhat tren bus AHB
  wire ahb_hreadyout;
  assign vif_ahb.HREADYOUT = ahb_hreadyout;   // HREADY cua bus = HREADYOUT (mac dinh cua interface)
  ahb3lite_apb_bridge #(.HADDR_SIZE(32), .HDATA_SIZE(32), .PADDR_SIZE(32), .PDATA_SIZE(32), .SYNC_DEPTH(3)) u_ahb2apb (
    .HRESETn(rst_n), .HCLK(clk),
    .HSEL(1'b1), .HADDR(vif_ahb.HADDR), .HWDATA(vif_ahb.HWDATA), .HRDATA(vif_ahb.HRDATA),
    .HWRITE(vif_ahb.HWRITE), .HSIZE(vif_ahb.HSIZE), .HBURST(vif_ahb.HBURST), .HPROT(vif_ahb.HPROT),
    .HTRANS(vif_ahb.HTRANS), .HMASTLOCK(vif_ahb.HMASTLOCK), .HREADYOUT(ahb_hreadyout), .HREADY(vif_ahb.HREADY),
    .HRESP(vif_ahb.HRESP),
    .PRESETn(rst_n), .PCLK(clk),
    .PSEL(vif_apb.PSEL), .PENABLE(vif_apb.PENABLE), .PPROT(vif_apb.PPROT), .PWRITE(vif_apb.PWRITE),
    .PSTRB(vif_apb.PSTRB), .PADDR(vif_apb.PADDR), .PWDATA(vif_apb.PWDATA),
    .PRDATA(vif_apb.PRDATA), .PREADY(vif_apb.PREADY), .PSLVERR(vif_apb.PSLVERR)
  );

  // Bo nho APB (64 KB; ngoai vung thi PSLVERR)
  apb_mem_slave #(16384) u_apb_mem (
    .clk(clk), .rst_n(rst_n),
    .paddr(vif_apb.PADDR), .psel(vif_apb.PSEL), .penable(vif_apb.PENABLE), .pwrite(vif_apb.PWRITE),
    .pwdata(mem_pwdata), .pstrb(mem_pstrb),
    .prdata(vif_apb.PRDATA), .pready(vif_apb.PREADY), .pslverr(vif_apb.PSLVERR)
  );

  // Cau hinh UVM
  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top*", "axi_vif", vif_axi);
    uvm_config_db#(virtual ahb_if)::set(null, "uvm_test_top*", "ahb_vif", vif_ahb);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top*", "apb_vif", vif_apb);
  end

endmodule

`endif
