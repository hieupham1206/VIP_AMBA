// Self-test cho protocol checker AHB va SVA cua interface.
`timescale 1ns/1ps

`define AHB_SELFTEST_RULES {"ALIGNMENT,HSIZE_LIMIT,HTRANS_IDLE_TO_SEQ,HTRANS_BUSY_TO_NONSEQ_IDLE,BURST_1KB_BOUNDARY,", \
  "BURST_LENGTH,BURST_EARLY_TERM,HMASTLOCK_IDLE_AFTER,HTRANS_SEQ_OUTSIDE_BURST,HTRANS_BUSY_OUTSIDE_BURST,", \
  "BURST_BUSY_AFTER_LAST,BURST_HSIZE_CONST,BURST_HWRITE_CONST,BURST_HBURST_CONST,BURST_HPROT_CONST,", \
  "BURST_HMASTLOCK_CONST,BURST_ADDR_SEQ,IDLE_BUSY_ZERO_WAIT,HWDATA_STABLE,NO_X_HWDATA,NO_X_HRDATA,", \
  "HREADY_TIMEOUT,ADDR_STABLE,CTRL_STABLE,CTRL_STABLE_HPROT,NO_X_HTRANS,NO_X_HRESP,NO_X_ADDR,NO_X_CTRL,", \
  "NO_X_HPROT,RESET_VALUES_HTRANS,RESET_VALUES_HREADY,RESET_VALUES_HRESP,ERROR_CYCLE1,ERROR_CYCLE2_READY,", \
  "ERROR_CYCLE2_RESP,ERROR_CYCLE2_HTRANS,CTRL_STABLE_HMASTLOCK,NO_X_HMASTLOCK,NO_X_HSEL,IDLE_ALIGNMENT,",   "HREADY_MAX_WAIT,RESET_VALUES_CTRL,AHB_BUS_WIDTH"}

module tb_ahb_chk_selftest;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import ahb_pkg::*;

  localparam bit [1:0] IDLE = 2'b00, BUSY = 2'b01, NSEQ = 2'b10, SEQ = 2'b11;
  localparam bit [2:0] SINGLE = 3'b000, INCR = 3'b001, WRAP4 = 3'b010, INCR4 = 3'b011, INCR8 = 3'b101;

  logic clk = 0, rstn = 0;
  always #5 clk = ~clk;

  ahb_if vif (clk, rstn);

  logic [31:0] haddr = 0, hwdata = 0, hrdata = 0;
  logic [1:0]  htrans = IDLE;
  logic        hwrite = 0, hready = 1, hresp = 0, hlock = 0, hsel = 1;
  logic [2:0]  hsize = 3'd2, hburst = SINGLE;
  logic [3:0]  hprot = 4'h3;
  assign vif.HADDR = haddr;   assign vif.HTRANS = htrans; assign vif.HWRITE = hwrite;
  assign vif.HSIZE = hsize;   assign vif.HBURST = hburst; assign vif.HPROT = hprot;
  assign vif.HMASTLOCK = hlock; assign vif.HWDATA = hwdata;
  assign vif.HRDATA = hrdata; assign vif.HREADY = hready; assign vif.HRESP = hresp;
  assign vif.HSEL = hsel;

  task automatic tick(int n = 1); repeat (n) @(posedge clk); #1; endtask
  // Mot chu ky: address phase tren bus + response data phase cua transfer truoc
  task automatic cyc(bit [1:0] t, logic [31:0] a = 0, bit [2:0] b = SINGLE, bit [2:0] s = 3'd2, bit w = 0,
                     bit rdy = 1, bit rsp = 0, logic [31:0] wd = 32'h0);
    htrans = t; haddr = a; hburst = b; hsize = s; hwrite = w; hready = rdy; hresp = rsp; hwdata = wd;
    tick();
  endtask
  task automatic idle(int n = 1); repeat (n) cyc(IDLE); endtask
  task automatic do_reset();
    htrans = IDLE; hready = 1; hresp = 0; hlock = 0; hsel = 1; hprot = 4'h3; hrdata = 0; haddr = 0; hsize = 3'd2;
    rstn = 0; tick(2); rstn = 1; tick(2);
  endtask
  task automatic scenario(string name);
    `uvm_info("SELFTEST", {"scenario: ", name}, UVM_LOW)
  endtask

  class ahb_checker_selftest extends uvm_test;
    `uvm_component_utils(ahb_checker_selftest)
    static ahb_checker_selftest inst;
    ahb_agent_cfg        cfg, cfg2;
    ahb_protocol_checker chk, chk2;

    function new(string name = "ahb_checker_selftest", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      inst = this;
      uvm_config_db#(string)::set(null, "*", "vip_expect", `AHB_SELFTEST_RULES);
      uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
      cfg = ahb_agent_cfg::type_id::create("cfg");
      uvm_config_db#(ahb_agent_cfg)::set(this, "chk", "cfg", cfg);
      chk = ahb_protocol_checker::type_id::create("chk", this);
      // checker thu hai tren cung bus: phia slave cua interconnect multi-layer (cho phep ket thuc
      // burst som) voi bus du lieu 48 bit khong hop le (AHB_BUS_WIDTH)
      cfg2 = ahb_agent_cfg::type_id::create("cfg2");
      cfg2.allow_burst_term = 1;
      cfg2.data_width       = 48;
      uvm_config_db#(ahb_agent_cfg)::set(this, "chk2", "cfg", cfg2);
      chk2 = ahb_protocol_checker::type_id::create("chk2", this);
      vip_expect_monitor::install(this);
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      uvm_event_pool::get_global("selftest_done").wait_trigger();
      phase.drop_objection(this);
    endtask
  endclass

  initial begin
    uvm_config_db#(virtual ahb_if)::set(null, "*", "vif", vif);
    run_test();
  end

  initial begin
    static uvm_event done = uvm_event_pool::get_global("selftest_done");
    do_reset();

    scenario("legal: INCR4 write, WRAP4 read with a wait state, INCR with BUSY, ERROR response");
    cyc(NSEQ, 32'h100, INCR4, 2, 1);
    cyc(SEQ,  32'h104, INCR4, 2, 1, 1, 0, 32'hA0);
    cyc(SEQ,  32'h108, INCR4, 2, 1, 1, 0, 32'hA1);
    cyc(SEQ,  32'h10C, INCR4, 2, 1, 1, 0, 32'hA2);
    cyc(IDLE, 0, SINGLE, 2, 0, 1, 0, 32'hA3);
    cyc(NSEQ, 32'h38, WRAP4, 2, 0);
    cyc(SEQ,  32'h3C, WRAP4, 2, 0, 0);          // wait state o beat 0
    cyc(SEQ,  32'h3C, WRAP4, 2, 0, 1);
    cyc(SEQ,  32'h30, WRAP4, 2, 0);
    cyc(SEQ,  32'h34, WRAP4, 2, 0);
    idle(2);
    cyc(NSEQ, 32'h200, INCR, 2, 1);
    cyc(BUSY, 32'h204, INCR, 2, 1, 1, 0, 32'hB0);
    cyc(SEQ,  32'h204, INCR, 2, 1, 1, 0, 32'h0);
    cyc(BUSY, 32'h208, INCR, 2, 1, 1, 0, 32'hB1);
    idle(2);                                      // INCR duoc ket thuc sau BUSY
    cyc(NSEQ, 32'h300, INCR4, 2, 0);
    cyc(SEQ,  32'h304, INCR4, 2, 0, 0, 1);       // chu ky ERROR 1: master huy
    cyc(IDLE, 0, SINGLE, 2, 0, 1, 1);             // chu ky ERROR 2
    idle(3);

    scenario("ALIGNMENT");                  cyc(NSEQ, 32'h101); idle(2); do_reset();
    scenario("HSIZE_LIMIT");                cyc(NSEQ, 32'h100, SINGLE, 3); idle(2); do_reset();
    scenario("HTRANS_IDLE_TO_SEQ");         cyc(SEQ, 32'h100, INCR4); idle(2); do_reset();
    scenario("HTRANS_BUSY_TO_NONSEQ_IDLE"); cyc(NSEQ, 32'h100, INCR4); cyc(BUSY, 32'h104, INCR4); idle(2); do_reset();
    scenario("BURST_1KB_BOUNDARY");         cyc(NSEQ, 32'h3F8, INCR4); cyc(SEQ, 32'h3FC, INCR4); cyc(SEQ, 32'h400, INCR4); cyc(SEQ, 32'h404, INCR4); idle(2); do_reset();
    scenario("BURST_LENGTH");               cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h104, INCR4); cyc(SEQ, 32'h108, INCR4); cyc(SEQ, 32'h10C, INCR4); cyc(SEQ, 32'h110, INCR4); idle(2); do_reset();
    scenario("BURST_EARLY_TERM");           cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h104, INCR4); cyc(NSEQ, 32'h200); idle(2); do_reset();
    if (ahb_checker_selftest::inst.chk2.rule_count("BURST_EARLY_TERM") != 0)
      `uvm_error("SELFTEST_FALSE_POSITIVE", "BURST_EARLY_TERM reported with allow_burst_term = 1")
    scenario("HMASTLOCK_IDLE_AFTER");       hlock = 1; cyc(NSEQ, 32'h100); hlock = 0; cyc(NSEQ, 32'h200); idle(2); do_reset();
    scenario("HTRANS_SEQ_OUTSIDE_BURST");   cyc(NSEQ, 32'h100); cyc(SEQ, 32'h104); idle(2); do_reset();
    scenario("HTRANS_BUSY_OUTSIDE_BURST");  cyc(NSEQ, 32'h100); cyc(BUSY, 32'h104); idle(2); do_reset();
    scenario("BURST_BUSY_AFTER_LAST");      cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h104, INCR4); cyc(SEQ, 32'h108, INCR4); cyc(SEQ, 32'h10C, INCR4); cyc(BUSY, 32'h110, INCR4); idle(2); do_reset();
    scenario("BURST_HSIZE_CONST");          cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h104, INCR4, 1); idle(2); do_reset();
    scenario("BURST_HWRITE_CONST");         cyc(NSEQ, 32'h100, INCR4, 2, 0); cyc(SEQ, 32'h104, INCR4, 2, 1); idle(2); do_reset();
    scenario("BURST_HBURST_CONST");         cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h104, INCR8); idle(2); do_reset();
    scenario("BURST_HPROT_CONST");          cyc(NSEQ, 32'h100, INCR4); hprot = 4'hF; cyc(SEQ, 32'h104, INCR4); idle(2); do_reset();
    scenario("BURST_HMASTLOCK_CONST");      cyc(NSEQ, 32'h100, INCR4); hlock = 1; cyc(SEQ, 32'h104, INCR4); hlock = 0; idle(2); do_reset();
    scenario("BURST_ADDR_SEQ");             cyc(NSEQ, 32'h100, INCR4); cyc(SEQ, 32'h108, INCR4); idle(2); do_reset();
    scenario("IDLE_BUSY_ZERO_WAIT");        cyc(IDLE); cyc(IDLE, 0, SINGLE, 2, 0, 0); idle(2); do_reset();
    scenario("HWDATA_STABLE");              cyc(NSEQ, 32'h100, SINGLE, 2, 1); cyc(IDLE, 0, SINGLE, 2, 0, 0, 0, 32'h11); cyc(IDLE, 0, SINGLE, 2, 0, 1, 0, 32'h22); idle(2); do_reset();
    scenario("NO_X_HWDATA");                cyc(NSEQ, 32'h100, SINGLE, 2, 1); cyc(IDLE, 0, SINGLE, 2, 0, 1, 0, 'x); idle(2); do_reset();
    scenario("NO_X_HRDATA");                cyc(NSEQ, 32'h100); hrdata = 'x; cyc(IDLE); hrdata = 0; idle(2); do_reset();
    scenario("HREADY_TIMEOUT");             cyc(NSEQ, 32'h100); repeat (1001) cyc(IDLE, 0, SINGLE, 2, 0, 0); idle(2); do_reset();
    scenario("ADDR_STABLE");                cyc(NSEQ, 32'h100); cyc(NSEQ, 32'h200, SINGLE, 2, 0, 0); cyc(NSEQ, 32'h204, SINGLE, 2, 0, 1); idle(2); do_reset();
    scenario("CTRL_STABLE");                cyc(NSEQ, 32'h100); cyc(NSEQ, 32'h200, SINGLE, 2, 0, 0); cyc(NSEQ, 32'h200, SINGLE, 1, 0, 1); idle(2); do_reset();
    scenario("CTRL_STABLE_HPROT");          cyc(NSEQ, 32'h100); cyc(NSEQ, 32'h200, SINGLE, 2, 0, 0); hprot = 4'h1; cyc(NSEQ, 32'h200, SINGLE, 2, 0, 1); idle(2); do_reset();
    scenario("CTRL_STABLE_HMASTLOCK");      cyc(NSEQ, 32'h100); cyc(NSEQ, 32'h200, SINGLE, 2, 0, 0); hlock = 1; cyc(NSEQ, 32'h200, SINGLE, 2, 0, 1); hlock = 0; idle(2); do_reset();
    scenario("NO_X_HMASTLOCK");             hlock = 1'bx; cyc(NSEQ, 32'h100); hlock = 0; idle(2); do_reset();
    scenario("NO_X_HSEL");                  hsel = 1'bx; cyc(NSEQ, 32'h100); hsel = 1; idle(2); do_reset();
    scenario("IDLE_ALIGNMENT");             cyc(IDLE, 32'h102); idle(2); do_reset();
    scenario("HREADY_MAX_WAIT");            cyc(NSEQ, 32'h100); repeat (17) cyc(IDLE, 0, SINGLE, 2, 0, 0); idle(2); do_reset();
    scenario("RESET_VALUES_CTRL");          rstn = 0; haddr = 'x; hburst = 'x; tick(3); haddr = 0; hburst = SINGLE; do_reset();
    scenario("NO_X_HTRANS");                htrans = 'x; tick(); do_reset();
    scenario("NO_X_HRESP");                 hresp = 1'bx; tick(); do_reset();
    scenario("NO_X_ADDR/CTRL/HPROT");       htrans = NSEQ; haddr = 'x; hwrite = 1'bx; hprot = 'x; tick(); do_reset();
    scenario("RESET_VALUES");               rstn = 0; htrans = NSEQ; hready = 0; hresp = 1; tick(3); do_reset();
    scenario("ERROR_CYCLE1");               cyc(NSEQ, 32'h100); cyc(IDLE, 0, SINGLE, 2, 0, 1, 1); idle(2); do_reset();
    scenario("ERROR_CYCLE2_READY");         cyc(NSEQ, 32'h100); cyc(IDLE, 0, SINGLE, 2, 0, 0, 1); cyc(IDLE, 0, SINGLE, 2, 0, 0, 1); idle(2); do_reset();
    scenario("ERROR_CYCLE2_RESP");          cyc(NSEQ, 32'h100); cyc(IDLE, 0, SINGLE, 2, 0, 0, 1); cyc(IDLE, 0, SINGLE, 2, 0, 1, 0); idle(2); do_reset();
    scenario("ERROR_CYCLE2_HTRANS");        cyc(NSEQ, 32'h100); cyc(NSEQ, 32'h200, SINGLE, 2, 0, 0, 1); cyc(NSEQ, 32'h300, SINGLE, 2, 0, 1, 1); idle(2); do_reset();
    tick(5);
    done.trigger();
  end
endmodule
