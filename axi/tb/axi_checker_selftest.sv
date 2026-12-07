// Self-test cho protocol checker AXI4 / AXI4-Lite va SVA cua interface.
`timescale 1ns/1ps

`define AXI_SELFTEST_RULES {"AXI_ERRM_AWVALID_RESET,AXI_ERRM_ARVALID_RESET,AXI_ERRM_WVALID_RESET,AXI_ERRS_RVALID_RESET,", \
  "AXI_ERRS_BVALID_RESET,RESET_EXIT_VALID,NO_X_awvalid,NO_X_wvalid,NO_X_arvalid,NO_X_VALID,NO_X_SLAVE_VALID,NO_X_READY,", \
  "NO_X_AW_PAYLOAD,NO_X_AW_ATTR,NO_X_AR_PAYLOAD,NO_X_AR_ATTR,NO_X_WSTRB,NO_X_WLAST,NO_X_WDATA,NO_X_BRESP,NO_X_BID,", \
  "NO_X_RRESP,NO_X_RLAST,NO_X_RID,NO_X_RDATA,B_BEFORE_AW,B_BEFORE_WLAST,R_BEFORE_AR,B_SAME_CYCLE_AW,B_SAME_CYCLE_WLAST,R_SAME_CYCLE_AR,", \
  "AW_TIMEOUT,AW_STABLE,AW_STABLE_ADDR,AW_STABLE_LEN,AW_STABLE_SIZE,AW_STABLE_BURST,AW_STABLE_ID,AW_STABLE_LOCK,", \
  "AW_STABLE_CACHE,AW_STABLE_PROT,AW_STABLE_QOS,AW_STABLE_REGION,AW_STABLE_USER,AW_4KB,AW_WRAP_LEN,AW_WRAP_ALIGN,", \
  "AW_FIXED_LEN,AW_SIZE_LIMIT,AW_NO_RSVD_BURST,AW_CACHE_RSVD,AW_EXCL_LEN,AW_EXCL_SIZE,AW_EXCL_ALIGN,", \
  "AW_EXCL_FIXED,LITE_AW_LEN,LITE_AW_SIZE,LITE_AW_BURST,LITE_AW_LOCK,", \
  "AR_TIMEOUT,AR_STABLE,AR_STABLE_ADDR,AR_STABLE_LEN,AR_STABLE_SIZE,AR_STABLE_BURST,AR_STABLE_ID,AR_STABLE_LOCK,", \
  "AR_STABLE_CACHE,AR_STABLE_PROT,AR_STABLE_QOS,AR_STABLE_REGION,AR_STABLE_USER,AR_4KB,AR_WRAP_LEN,AR_WRAP_ALIGN,", \
  "AR_FIXED_LEN,AR_SIZE_LIMIT,AR_NO_RSVD_BURST,AR_CACHE_RSVD,AR_EXCL_LEN,AR_EXCL_SIZE,AR_EXCL_ALIGN,", \
  "AR_EXCL_FIXED,LITE_AR_LEN,LITE_AR_SIZE,LITE_AR_BURST,LITE_AR_LOCK,", \
  "W_TIMEOUT,W_STABLE,W_STABLE_DATA,W_STABLE_STRB,W_STABLE_LAST,W_STABLE_USER,WSTRB_ACTIVE_LANES,WLAST_POSITION,", \
  "WLAST_NOT_EARLY,WLAST_MATCH_AWLEN,EXCL_WR_BEFORE_RD_DONE,EXCL_WR_MATCH,EXCL_WR_EXOKAY_NO_RD,", \
  "B_TIMEOUT,B_STABLE,B_STABLE_RESP,B_STABLE_ID,B_STABLE_USER,LITE_BRESP_EXOKAY,BRESP_EXOKAY_MATCH,BID_MATCH,", \
  "R_TIMEOUT,R_STABLE,R_STABLE_DATA,R_STABLE_RESP,R_STABLE_LAST,R_STABLE_ID,R_STABLE_USER,LITE_RRESP_EXOKAY,", \
  "RRESP_EXOKAY_MATCH,RLAST_POSITION,RLAST_NOT_EARLY,RID_MATCH,B_RESP_TIMEOUT,R_RESP_TIMEOUT,", \
  "AW_EXCL_CACHEABLE,AR_EXCL_CACHEABLE,EXCL_WR_CTRL_MATCH,EXCL_WR_AFTER_RD_OKAY,EXCL_WR_EXOKAY_RD_OKAY,", \
  "EXCL_EXOKAY_AFTER_CONFLICT,AXREGION_4KB_CONST,WSTRB_IDLE,LITE_DATA_WIDTH,", \
  "EOS_WDATA_OUTSTANDING,EOS_WRITE_OUTSTANDING,EOS_READ_OUTSTANDING"}

// Thanh ghi stimulus cua mot bus. Tin hieu axi_if la net (do clocking
// block cua cac agent VIP lai), nen bench lai cac bien nay roi
// gan chung len bus, giong self-test cua APB va AHB.
`ifndef AXI_IF_DATA_WIDTH
  `define AXI_IF_DATA_WIDTH 32
`endif
interface axi_stim_if;
  localparam int DW = `AXI_IF_DATA_WIDTH;
  logic [7:0] awid;
  logic [31:0] awaddr;
  logic [7:0] awlen;
  logic [2:0] awsize;
  logic [1:0] awburst;
  logic       awlock;
  logic [3:0] awcache;
  logic [2:0] awprot;
  logic [3:0] awqos;
  logic [3:0] awregion;
  logic awuser;
  logic awvalid;
  logic awready;
  logic [DW-1:0] wdata;
  logic [DW/8-1:0] wstrb;
  logic wuser;
  logic wlast;
  logic wvalid;
  logic wready;
  logic [7:0] bid;
  logic [1:0] bresp;
  logic buser;
  logic bvalid;
  logic bready;
  logic [7:0] arid;
  logic [31:0] araddr;
  logic [7:0] arlen;
  logic [2:0] arsize;
  logic [1:0] arburst;
  logic       arlock;
  logic [3:0] arcache;
  logic [2:0] arprot;
  logic [3:0] arqos;
  logic [3:0] arregion;
  logic aruser;
  logic arvalid;
  logic arready;
  logic [7:0] rid;
  logic [DW-1:0] rdata;
  logic [1:0] rresp;
  logic ruser;
  logic rlast;
  logic rvalid;
  logic rready;
endinterface

module tb_axi_chk_selftest;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import axi_pkg::*;

  localparam bit [1:0] FIXED = 2'b00, INCR = 2'b01, WRAP = 2'b10;
  localparam bit [1:0] OKAY = 2'b00, EXOKAY = 2'b01;

  logic clk = 0, rstn = 0;
  always #5 clk = ~clk;

  axi_if v_bus  (clk, rstn);   // AXI4
  axi_if vl_bus (clk, rstn);   // AXI4-Lite
  axi_stim_if v_st();
  axi_stim_if vl_st();
  // stimulus -> bus
  `define AXI_STIM_CONNECT(BUS, STIM) \
    assign BUS.awid = STIM.awid; \
    assign BUS.awaddr = STIM.awaddr; \
    assign BUS.awlen = STIM.awlen; \
    assign BUS.awsize = STIM.awsize; \
    assign BUS.awburst = STIM.awburst; \
    assign BUS.awlock = STIM.awlock; \
    assign BUS.awcache = STIM.awcache; \
    assign BUS.awprot = STIM.awprot; \
    assign BUS.awqos = STIM.awqos; \
    assign BUS.awregion = STIM.awregion; \
    assign BUS.awuser = STIM.awuser; \
    assign BUS.awvalid = STIM.awvalid; \
    assign BUS.awready = STIM.awready; \
    assign BUS.wdata = STIM.wdata; \
    assign BUS.wstrb = STIM.wstrb; \
    assign BUS.wuser = STIM.wuser; \
    assign BUS.wlast = STIM.wlast; \
    assign BUS.wvalid = STIM.wvalid; \
    assign BUS.wready = STIM.wready; \
    assign BUS.bid = STIM.bid; \
    assign BUS.bresp = STIM.bresp; \
    assign BUS.buser = STIM.buser; \
    assign BUS.bvalid = STIM.bvalid; \
    assign BUS.bready = STIM.bready; \
    assign BUS.arid = STIM.arid; \
    assign BUS.araddr = STIM.araddr; \
    assign BUS.arlen = STIM.arlen; \
    assign BUS.arsize = STIM.arsize; \
    assign BUS.arburst = STIM.arburst; \
    assign BUS.arlock = STIM.arlock; \
    assign BUS.arcache = STIM.arcache; \
    assign BUS.arprot = STIM.arprot; \
    assign BUS.arqos = STIM.arqos; \
    assign BUS.arregion = STIM.arregion; \
    assign BUS.aruser = STIM.aruser; \
    assign BUS.arvalid = STIM.arvalid; \
    assign BUS.arready = STIM.arready; \
    assign BUS.rid = STIM.rid; \
    assign BUS.rdata = STIM.rdata; \
    assign BUS.rresp = STIM.rresp; \
    assign BUS.ruser = STIM.ruser; \
    assign BUS.rlast = STIM.rlast; \
    assign BUS.rvalid = STIM.rvalid; \
    assign BUS.rready = STIM.rready;
  `AXI_STIM_CONNECT(v_bus, v_st)
  `AXI_STIM_CONNECT(vl_bus, vl_st)
  `undef AXI_STIM_CONNECT

  // cac kich ban ben duoi lai bus qua cac handle nay
  virtual axi_stim_if v  = v_st;
  virtual axi_stim_if vl = vl_st;

  task automatic tick(int n = 1); repeat (n) @(posedge clk); #1; endtask

  // Dua moi tin hieu cua bus ve gia tri idle (READY cao)
  task automatic defaults(virtual axi_stim_if b);
    b.awvalid = 0; b.awid = 0; b.awaddr = 0; b.awlen = 0; b.awsize = 2; b.awburst = INCR; b.awlock = 0;
    b.awcache = 0; b.awprot = 0; b.awqos = 0; b.awregion = 0; b.awuser = 0; b.awready = 1;
    b.wvalid = 0; b.wdata = 0; b.wstrb = 0; b.wlast = 0; b.wuser = 0; b.wready = 1;
    b.bvalid = 0; b.bid = 0; b.bresp = 0; b.buser = 0; b.bready = 1;
    b.arvalid = 0; b.arid = 0; b.araddr = 0; b.arlen = 0; b.arsize = 2; b.arburst = INCR; b.arlock = 0;
    b.arcache = 0; b.arprot = 0; b.arqos = 0; b.arregion = 0; b.aruser = 0; b.arready = 1;
    b.rvalid = 0; b.rid = 0; b.rdata = 0; b.rresp = 0; b.rlast = 0; b.ruser = 0; b.rready = 1;
  endtask
  task automatic do_reset();
    defaults(v); defaults(vl);
    rstn = 0; tick(2); rstn = 1; tick(2);
  endtask
  task automatic scenario(string name);
    `uvm_info("SELFTEST", {"scenario: ", name}, UVM_LOW)
  endtask

  // handshake mot chu ky tren bus b (READY da cao san)
  task automatic aw(virtual axi_stim_if b, int id, logic [31:0] a, int len = 0, int size = 2, bit [1:0] burst = INCR, bit lock = 0);
    b.awvalid = 1; b.awid = id; b.awaddr = a; b.awlen = len; b.awsize = size; b.awburst = burst; b.awlock = lock;
    tick(); b.awvalid = 0;
  endtask
  task automatic w(virtual axi_stim_if b, logic [31:0] d, logic [3:0] s = 4'hF, bit last = 1);
    b.wvalid = 1; b.wdata = d; b.wstrb = s; b.wlast = last;
    tick(); b.wvalid = 0; b.wlast = 0;
  endtask
  task automatic bresp(virtual axi_stim_if b, int id, bit [1:0] r = OKAY);
    b.bvalid = 1; b.bid = id; b.bresp = r;
    tick(); b.bvalid = 0;
  endtask
  task automatic ar(virtual axi_stim_if b, int id, logic [31:0] a, int len = 0, int size = 2, bit [1:0] burst = INCR, bit lock = 0);
    b.arvalid = 1; b.arid = id; b.araddr = a; b.arlen = len; b.arsize = size; b.arburst = burst; b.arlock = lock;
    tick(); b.arvalid = 0;
  endtask
  task automatic r(virtual axi_stim_if b, int id, logic [31:0] d, bit last = 1, bit [1:0] rr = OKAY);
    b.rvalid = 1; b.rid = id; b.rdata = d; b.rresp = rr; b.rlast = last;
    tick(); b.rvalid = 0; b.rlast = 0;
  endtask
  // Ghi / doc mot beat tren bus b
  task automatic wr1(virtual axi_stim_if b, int id, logic [31:0] a, bit [1:0] rsp = OKAY);
    aw(b, id, a); w(b, a); bresp(b, id, rsp);
  endtask
  task automatic rd1(virtual axi_stim_if b, int id, logic [31:0] a, bit [1:0] rsp = OKAY);
    ar(b, id, a); r(b, id, ~a, 1, rsp);
  endtask
  // AW / AR dang cho voi READY thap mot chu ky (chu ky sau duoc doi payload)
  task automatic aw_wait(); v.awready = 0; v.awvalid = 1; v.awid = 1; v.awaddr = 32'h100; v.awlen = 0; tick(); endtask
  task automatic ar_wait(); v.arready = 0; v.arvalid = 1; v.arid = 1; v.araddr = 32'h100; v.arlen = 0; tick(); endtask
  task automatic w_wait();  aw(v, 1, 32'h100); v.wready = 0; v.wvalid = 1; v.wdata = 32'h1; v.wstrb = 4'hF; v.wlast = 1; tick(); endtask
  task automatic b_wait();  aw(v, 1, 32'h100); w(v, 1); v.bready = 0; v.bvalid = 1; v.bid = 1; v.bresp = OKAY; tick(); endtask
  task automatic r_wait();  ar(v, 1, 32'h100); v.rready = 0; v.rvalid = 1; v.rid = 1; v.rdata = 32'h1; v.rresp = OKAY; v.rlast = 1; tick(); endtask

  class axi_checker_selftest extends uvm_test;
    `uvm_component_utils(axi_checker_selftest)
    static axi_checker_selftest inst;
    axi_agent_cfg cfg4, cfgl, cfgw;
    axi_protocol_checker chk4, chkl, chkw;

    function new(string name = "axi_checker_selftest", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      inst = this;
      uvm_config_db#(string)::set(null, "*", "vip_expect", `AXI_SELFTEST_RULES);
      uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
      cfg4 = axi_agent_cfg::type_id::create("cfg4");
      if (!uvm_config_db#(virtual axi_if)::get(this, "", "v4", cfg4.vif)) `uvm_fatal("SELFTEST", "v4 not set")
      cfgl = axi_agent_cfg::type_id::create("cfgl");
      if (!uvm_config_db#(virtual axi_if)::get(this, "", "vl", cfgl.vif)) `uvm_fatal("SELFTEST", "vl not set")
      cfgl.protocol = AXI4_LITE;
      uvm_config_db#(axi_agent_cfg)::set(this, "chk4", "cfg", cfg4);
      uvm_config_db#(axi_agent_cfg)::set(this, "chkl", "cfg", cfgl);
      chk4 = axi_protocol_checker::type_id::create("chk4", this);
      chkl = axi_protocol_checker::type_id::create("chkl", this);
      // checker thu ba: bus AXI4-Lite khai bao rong 128 bit (LITE_DATA_WIDTH)
      cfgw = axi_agent_cfg::type_id::create("cfgw");
      cfgw.vif = cfgl.vif;
      cfgw.protocol = AXI4_LITE;
      cfgw.data_width = 128;
      uvm_config_db#(axi_agent_cfg)::set(this, "chkw", "cfg", cfgw);
      chkw = axi_protocol_checker::type_id::create("chkw", this);
      vip_expect_monitor::install(this);
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      uvm_event_pool::get_global("selftest_done").wait_trigger();
      phase.drop_objection(this);
    endtask
  endclass

  initial begin
    uvm_config_db#(virtual axi_if)::set(null, "*", "v4", v_bus);
    uvm_config_db#(virtual axi_if)::set(null, "*", "vl", vl_bus);
    run_test();
  end

  initial begin
    static uvm_event done = uvm_event_pool::get_global("selftest_done");
    defaults(v); defaults(vl);
    do_reset();

    scenario("legal traffic");
    aw(v, 1, 32'h100, 1); w(v, 32'h11, 4'hF, 0); w(v, 32'h12); bresp(v, 1);          // INCR x2
    ar(v, 2, 32'h100, 1); r(v, 2, 32'h11, 0); r(v, 2, 32'h12);                         // doc INCR x2
    aw(v, 3, 32'h101, 0, 0); w(v, 32'h0000_AA00, 4'h2); bresp(v, 3);                   // narrow khong can
    aw(v, 4, 32'h103, 1, 1); w(v, 32'hBB00_0000, 4'h8, 0); w(v, 32'h0000_CCCC, 4'h3); bresp(v, 4); // INCR halfword khong can
    aw(v, 5, 32'h138, 3, 2, WRAP); w(v, 1, 4'hF, 0); w(v, 2, 4'hF, 0); w(v, 3, 4'hF, 0); w(v, 4); bresp(v, 5); // WRAP4
    w(v, 32'h21, 4'hF, 0); w(v, 32'h22); aw(v, 6, 32'h200, 1); bresp(v, 6);           // W truoc AW
    v.awready = 0; v.awvalid = 1; v.awid = 7; v.awaddr = 32'h300; v.awlen = 0; tick(); // back-pressure
    v.awready = 1; tick(); v.awvalid = 0; w(v, 7); bresp(v, 7);
    ar(v, 1, 32'h400, 1, 2, INCR, 1); r(v, 1, 1, 0, EXOKAY); r(v, 1, 2, 1, EXOKAY);    // doc exclusive
    aw(v, 1, 32'h400, 1, 2, INCR, 1); w(v, 1, 4'hF, 0); w(v, 2); bresp(v, 1, EXOKAY); // ghi exclusive khop
    wr1(vl, 0, 32'h40); rd1(vl, 0, 32'h40);                                           // AXI4-Lite
    tick(3);

    // rule reset
    scenario("VALID during reset");         rstn = 0; v.awvalid = 1; v.wvalid = 1; v.arvalid = 1; v.bvalid = 1; v.rvalid = 1; tick(2); do_reset();
    scenario("RESET_EXIT_VALID");           rstn = 0; tick(2); rstn = 1; v.awvalid = 1; v.awready = 0; tick(); do_reset();
    // X/Z
    scenario("NO_X valid/ready");           v.awvalid = 1'bx; v.wvalid = 1'bx; v.arvalid = 1'bx; v.bvalid = 1'bx; v.awready = 1'bx; tick(); do_reset();
    scenario("NO_X_AW/AR payload+attr");    v.awready = 0; v.arready = 0; v.awvalid = 1; v.awaddr = 'x; v.awcache = 'x;
                                            v.arvalid = 1; v.araddr = 'x; v.arqos = 'x; tick(); do_reset();
    scenario("NO_X_W");                     v.wready = 0; v.wvalid = 1; v.wstrb = 'x; v.wlast = 1'bx; tick();
                                            v.wstrb = 4'hF; v.wlast = 1; v.wdata = 'x; tick(); do_reset();
    scenario("NO_X_B");                     v.bready = 0; v.bvalid = 1; v.bresp = 'x; v.bid = 'x; tick(); do_reset();
    scenario("NO_X_R");                     v.rready = 0; v.rvalid = 1; v.rresp = 'x; v.rlast = 1'bx; v.rid = 'x; tick(); do_reset();
    scenario("NO_X_RDATA");                 ar(v, 1, 32'h100); r(v, 1, 'x); do_reset();
    // rang buoc giua kenh
    scenario("B_BEFORE_AW");                bresp(v, 0); do_reset();
    scenario("B_BEFORE_WLAST");             aw(v, 1, 32'h100); bresp(v, 1); do_reset();
    scenario("R_BEFORE_AR");                r(v, 0, 0); do_reset();
    scenario("B_SAME_CYCLE_AW");            w(v, 1); v.awvalid = 1; v.awid = 1; v.awaddr = 32'h100; v.awlen = 0; v.bvalid = 1; v.bid = 1; tick(); v.awvalid = 0; v.bvalid = 0; do_reset();
    scenario("B_SAME_CYCLE_WLAST");         aw(v, 1, 32'h100); v.wvalid = 1; v.wstrb = 4'hF; v.wlast = 1; v.bvalid = 1; v.bid = 1; tick(); v.wvalid = 0; v.bvalid = 0; do_reset();
    scenario("R_SAME_CYCLE_AR");            v.arvalid = 1; v.arid = 1; v.araddr = 32'h100; v.arlen = 0; v.rvalid = 1; v.rid = 1; v.rlast = 1; tick(); v.arvalid = 0; v.rvalid = 0; do_reset();
    // AW
    scenario("AW_TIMEOUT");                 v.awready = 0; v.awvalid = 1; tick(1001); do_reset();
    scenario("AW_STABLE");                  aw_wait(); v.awvalid = 0; tick(); do_reset();
    scenario("AW_STABLE_ADDR");             aw_wait(); v.awaddr = 32'h104; tick(); do_reset();
    scenario("AW_STABLE_LEN");              aw_wait(); v.awlen = 1; tick(); do_reset();
    scenario("AW_STABLE_SIZE");             aw_wait(); v.awsize = 1; tick(); do_reset();
    scenario("AW_STABLE_BURST");            aw_wait(); v.awburst = FIXED; tick(); do_reset();
    scenario("AW_STABLE_ID");               aw_wait(); v.awid = 2; tick(); do_reset();
    scenario("AW_STABLE_LOCK");             aw_wait(); v.awlock = 1; tick(); do_reset();
    scenario("AW_STABLE_CACHE");            aw_wait(); v.awcache = 4'h3; tick(); do_reset();
    scenario("AW_STABLE_PROT");             aw_wait(); v.awprot = 3'h1; tick(); do_reset();
    scenario("AW_STABLE_QOS");              aw_wait(); v.awqos = 4'h1; tick(); do_reset();
    scenario("AW_STABLE_REGION");           aw_wait(); v.awregion = 4'h1; tick(); do_reset();
    scenario("AW_STABLE_USER");             aw_wait(); v.awuser = 1; tick(); do_reset();
    scenario("AW_4KB");                     aw(v, 1, 32'hFF8, 3); do_reset();
    scenario("AW_WRAP_LEN");                aw(v, 1, 32'h100, 2, 2, WRAP); do_reset();
    scenario("AW_WRAP_ALIGN");              aw(v, 1, 32'h102, 3, 2, WRAP); do_reset();
    scenario("AW_FIXED_LEN");               aw(v, 1, 32'h100, 16, 2, FIXED); do_reset();
    scenario("AW_SIZE_LIMIT");              aw(v, 1, 32'h100, 0, 3); do_reset();
    scenario("AW_NO_RSVD_BURST");           aw(v, 1, 32'h100, 0, 2, 2'b11); do_reset();
    scenario("AW_CACHE_RSVD");              v.awcache = 4'b0100; aw(v, 1, 32'h100); do_reset();
    scenario("AW_EXCL_LEN");                aw(v, 1, 32'h100, 31, 2, INCR, 1); do_reset();
    scenario("AW_EXCL_SIZE");               aw(v, 1, 32'h100, 2, 2, INCR, 1); do_reset();
    scenario("AW_EXCL_ALIGN");              aw(v, 1, 32'h104, 1, 2, INCR, 1); do_reset();
    scenario("AW_EXCL_FIXED");              aw(v, 1, 32'h100, 0, 2, FIXED, 1); do_reset();
    scenario("LITE_AW_*");                  aw(vl, 0, 32'h100, 1, 1, FIXED, 1); do_reset();
    // AR
    scenario("AR_TIMEOUT");                 v.arready = 0; v.arvalid = 1; tick(1001); do_reset();
    scenario("AR_STABLE");                  ar_wait(); v.arvalid = 0; tick(); do_reset();
    scenario("AR_STABLE_ADDR");             ar_wait(); v.araddr = 32'h104; tick(); do_reset();
    scenario("AR_STABLE_LEN");              ar_wait(); v.arlen = 1; tick(); do_reset();
    scenario("AR_STABLE_SIZE");             ar_wait(); v.arsize = 1; tick(); do_reset();
    scenario("AR_STABLE_BURST");            ar_wait(); v.arburst = FIXED; tick(); do_reset();
    scenario("AR_STABLE_ID");               ar_wait(); v.arid = 2; tick(); do_reset();
    scenario("AR_STABLE_LOCK");             ar_wait(); v.arlock = 1; tick(); do_reset();
    scenario("AR_STABLE_CACHE");            ar_wait(); v.arcache = 4'h3; tick(); do_reset();
    scenario("AR_STABLE_PROT");             ar_wait(); v.arprot = 3'h1; tick(); do_reset();
    scenario("AR_STABLE_QOS");              ar_wait(); v.arqos = 4'h1; tick(); do_reset();
    scenario("AR_STABLE_REGION");           ar_wait(); v.arregion = 4'h1; tick(); do_reset();
    scenario("AR_STABLE_USER");             ar_wait(); v.aruser = 1; tick(); do_reset();
    scenario("AR_4KB");                     ar(v, 1, 32'hFF8, 3); do_reset();
    scenario("AR_WRAP_LEN");                ar(v, 1, 32'h100, 2, 2, WRAP); do_reset();
    scenario("AR_WRAP_ALIGN");              ar(v, 1, 32'h102, 3, 2, WRAP); do_reset();
    scenario("AR_FIXED_LEN");               ar(v, 1, 32'h100, 16, 2, FIXED); do_reset();
    scenario("AR_SIZE_LIMIT");              ar(v, 1, 32'h100, 0, 3); do_reset();
    scenario("AR_NO_RSVD_BURST");           ar(v, 1, 32'h100, 0, 2, 2'b11); do_reset();
    scenario("AR_CACHE_RSVD");              v.arcache = 4'b1000; ar(v, 1, 32'h100); do_reset();
    scenario("AR_EXCL_LEN");                ar(v, 1, 32'h100, 31, 2, INCR, 1); do_reset();
    scenario("AR_EXCL_SIZE");               ar(v, 1, 32'h100, 2, 2, INCR, 1); do_reset();
    scenario("AR_EXCL_ALIGN");              ar(v, 1, 32'h104, 1, 2, INCR, 1); do_reset();
    scenario("AR_EXCL_FIXED");              ar(v, 1, 32'h100, 0, 2, FIXED, 1); do_reset();
    scenario("LITE_AR_*");                  ar(vl, 0, 32'h100, 1, 1, FIXED, 1); do_reset();
    // W
    scenario("W_TIMEOUT");                  aw(v, 1, 32'h100); v.wready = 0; v.wvalid = 1; v.wstrb = 4'hF; v.wlast = 1; tick(1001); do_reset();
    scenario("W_STABLE");                   w_wait(); v.wvalid = 0; tick(); do_reset();
    scenario("W_STABLE_DATA");              w_wait(); v.wdata = 32'h2; tick(); do_reset();
    scenario("W_STABLE_STRB");              w_wait(); v.wstrb = 4'h3; tick(); do_reset();
    scenario("W_STABLE_LAST");              w_wait(); v.wlast = 0; tick(); do_reset();
    scenario("W_STABLE_USER");              w_wait(); v.wuser = 1; tick(); do_reset();
    scenario("WSTRB_ACTIVE_LANES");         aw(v, 1, 32'h100, 0, 0); w(v, 1, 4'hF); do_reset();
    scenario("WLAST_POSITION");             aw(v, 1, 32'h100, 3); w(v, 1, 4'hF, 0); w(v, 2, 4'hF, 1); do_reset();
    scenario("WLAST_NOT_EARLY");            aw(v, 1, 32'h100, 0); w(v, 1, 4'hF, 0); do_reset();
    scenario("WLAST_MATCH_AWLEN");          w(v, 1, 4'hF, 0); w(v, 2); aw(v, 1, 32'h100, 0); do_reset();
    // chuoi exclusive
    scenario("EXCL_WR_BEFORE_RD_DONE");     ar(v, 1, 32'h100, 0, 2, INCR, 1); aw(v, 1, 32'h100, 0, 2, INCR, 1); do_reset();
    scenario("EXCL_WR_MATCH");              ar(v, 1, 32'h100, 0, 2, INCR, 1); r(v, 1, 0, 1, EXOKAY); aw(v, 1, 32'h108, 0, 2, INCR, 1); do_reset();
    scenario("EXCL_WR_EXOKAY_NO_RD");       aw(v, 1, 32'h100, 0, 2, INCR, 1); w(v, 1); bresp(v, 1, EXOKAY); do_reset();
    // B
    scenario("B_TIMEOUT");                  aw(v, 1, 32'h100); w(v, 1); v.bready = 0; v.bvalid = 1; v.bid = 1; tick(1001); do_reset();
    scenario("B_STABLE");                   b_wait(); v.bvalid = 0; tick(); do_reset();
    scenario("B_STABLE_RESP");              b_wait(); v.bresp = 2'b10; tick(); do_reset();
    scenario("B_STABLE_ID");                b_wait(); v.bid = 2; tick(); do_reset();
    scenario("B_STABLE_USER");              b_wait(); v.buser = 1; tick(); do_reset();
    scenario("LITE_BRESP_EXOKAY");          wr1(vl, 0, 32'h40, EXOKAY); do_reset();
    scenario("BRESP_EXOKAY_MATCH");         wr1(v, 1, 32'h100, EXOKAY); do_reset();
    scenario("BID_MATCH");                  aw(v, 1, 32'h100); w(v, 1); bresp(v, 2); do_reset();
    // R
    scenario("R_TIMEOUT");                  ar(v, 1, 32'h100); v.rready = 0; v.rvalid = 1; v.rid = 1; v.rlast = 1; tick(1001); do_reset();
    scenario("R_STABLE");                   r_wait(); v.rvalid = 0; tick(); do_reset();
    scenario("B_RESP_TIMEOUT");             aw(v, 1, 32'h100); w(v, 1); tick(5001); do_reset();
    scenario("R_RESP_TIMEOUT");             ar(v, 1, 32'h100); tick(5001); do_reset();
    scenario("R_STABLE_DATA");              r_wait(); v.rdata = 32'h2; tick(); do_reset();
    scenario("R_STABLE_RESP");              r_wait(); v.rresp = 2'b10; tick(); do_reset();
    scenario("R_STABLE_LAST");              r_wait(); v.rlast = 0; tick(); do_reset();
    scenario("R_STABLE_ID");                r_wait(); v.rid = 2; tick(); do_reset();
    scenario("R_STABLE_USER");              r_wait(); v.ruser = 1; tick(); do_reset();
    scenario("LITE_RRESP_EXOKAY");          rd1(vl, 0, 32'h40, EXOKAY); do_reset();
    scenario("RRESP_EXOKAY_MATCH");         rd1(v, 1, 32'h100, EXOKAY); do_reset();
    scenario("RLAST_POSITION");             ar(v, 1, 32'h100, 3); r(v, 1, 0, 1); do_reset();
    scenario("RLAST_NOT_EARLY");            ar(v, 1, 32'h100, 0); r(v, 1, 0, 0); do_reset();
    scenario("RID_MATCH");                  ar(v, 1, 32'h100); r(v, 2, 0); do_reset();
    // response ghi theo tung transaction, W truoc AW
    begin
      automatic int unsigned n0 = axi_checker_selftest::inst.chk4.rule_count("B_BEFORE_WLAST");
      scenario("B_BEFORE_WLAST of the second write"); aw(v, 1, 32'h100); w(v, 1); aw(v, 2, 32'h200); bresp(v, 2); do_reset();
      if (axi_checker_selftest::inst.chk4.rule_count("B_BEFORE_WLAST") == n0)
        `uvm_error("SELFTEST_MISS", "B_BEFORE_WLAST not reported for a response before the data of its own write")
      n0 = axi_checker_selftest::inst.chk4.rule_count("WSTRB_ACTIVE_LANES");
      scenario("WSTRB_ACTIVE_LANES of W before AW"); w(v, 1, 4'hF); aw(v, 1, 32'h100, 0, 0); bresp(v, 1); do_reset();
      if (axi_checker_selftest::inst.chk4.rule_count("WSTRB_ACTIVE_LANES") == n0)
        `uvm_error("SELFTEST_MISS", "WSTRB_ACTIVE_LANES not reported for write data that preceded its address")
    end
    // exclusive access
    scenario("AW/AR_EXCL_CACHEABLE");       v.awcache = 4'b0110; v.arcache = 4'b1010; aw(v, 1, 32'h100, 0, 2, INCR, 1); ar(v, 2, 32'h100, 0, 2, INCR, 1); do_reset();
    scenario("EXCL_WR_CTRL_MATCH");         ar(v, 1, 32'h400, 0, 2, INCR, 1); r(v, 1, 0, 1, EXOKAY); v.awprot = 3'b001; aw(v, 1, 32'h400, 0, 2, INCR, 1); do_reset();
    scenario("EXCL_WR_EXOKAY_RD_OKAY");     ar(v, 1, 32'h400, 0, 2, INCR, 1); r(v, 1, 0, 1, OKAY); aw(v, 1, 32'h400, 0, 2, INCR, 1); w(v, 1); bresp(v, 1, EXOKAY); do_reset();
    begin
      automatic int unsigned n0 = axi_checker_selftest::inst.chk4.rule_count("EXCL_EXOKAY_AFTER_CONFLICT");
      scenario("legal: write of another ID elsewhere between exclusive read and write");
      ar(v, 1, 32'h400, 0, 2, INCR, 1); r(v, 1, 0, 1, EXOKAY); wr1(v, 2, 32'h800);
      aw(v, 1, 32'h400, 0, 2, INCR, 1); w(v, 1); bresp(v, 1, EXOKAY); do_reset();
      if (axi_checker_selftest::inst.chk4.rule_count("EXCL_EXOKAY_AFTER_CONFLICT") != n0)
        `uvm_error("SELFTEST_FALSE_POSITIVE", "EXCL_EXOKAY_AFTER_CONFLICT reported for a write to another address")
    end
    scenario("EXCL_EXOKAY_AFTER_CONFLICT"); ar(v, 1, 32'h400, 0, 2, INCR, 1); r(v, 1, 0, 1, EXOKAY); wr1(v, 2, 32'h400);
                                            aw(v, 1, 32'h400, 0, 2, INCR, 1); w(v, 1); bresp(v, 1, EXOKAY); do_reset();
    // region, strobe khi idle
    scenario("AXREGION_4KB_CONST");         v.awregion = 4'h1; wr1(v, 1, 32'h100); v.awregion = 4'h2; wr1(v, 1, 32'h200); do_reset();
    scenario("WSTRB_IDLE");                 v.wstrb = 4'h3; tick(); v.wstrb = 4'h5; tick(); do_reset();
    // cuoi mo phong: con transaction do dang tren bus
    scenario("EOS_*_OUTSTANDING");          aw(v, 1, 32'h100); w(v, 1); aw(v, 2, 32'h200); ar(v, 3, 32'h300);   // lenh ghi 1 khong co B, lenh ghi 2 khong co W, lenh doc 3 khong co R
    tick(5);
    done.trigger();
  end
endmodule
