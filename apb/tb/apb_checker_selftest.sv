// Self-test cho protocol checker APB va SVA cua interface.
`timescale 1ns/1ps

// Moi rule bench nay thu (checker procedural va SVA dung chung ten)
`define APB_SELFTEST_RULES {"SETUP_TO_ACCESS,PENABLE_SETUP_DEASSERT,TRANSFER_ABORTED,PENABLE_ONE_CYCLE,PSEL_MINIMUM_SETUP,", \
  "PADDR_STABLE_IN_ACCESS,PWRITE_STABLE_IN_ACCESS,PWDATA_STABLE_IN_ACCESS,PPROT_STABLE_IN_ACCESS,", \
  "PSTRB_STABLE_IN_ACCESS,PSTRB_READ_ZERO,PADDR_ALIGNMENT,PSLVERR_OUTSIDE_ACCESS,PSLVERR_BEFORE_PREADY,", \
  "PREADY_TIMEOUT,RESET_VALUES_PSEL,RESET_VALUES_PENABLE,NO_X_PSEL,NO_X_PENABLE,NO_X_PADDR,NO_X_PWRITE,", \
  "NO_X_PWDATA,NO_X_PRDATA,NO_X_PREADY,NO_X_PSLVERR,NO_X_PPROT,NO_X_PSTRB,IDLE_ADDR_HOLD,APB_BUS_WIDTH"}

module tb_apb_chk_selftest;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;
  typedef class apb_checker_selftest;

  logic clk = 0, rstn = 0;
  always #5 clk = ~clk;

  apb_if vif (clk, rstn);

  logic [31:0] paddr = 0, pwdata = 0, prdata = 0;
  logic        psel = 0, penable = 0, pwrite = 0, pready = 1, pslverr = 0;
  logic [3:0]  pstrb = 0;
  logic [2:0]  pprot = 0;
  assign vif.PADDR = paddr;   assign vif.PSEL = psel;     assign vif.PENABLE = penable;
  assign vif.PWRITE = pwrite; assign vif.PWDATA = pwdata; assign vif.PSTRB = pstrb;
  assign vif.PPROT = pprot;   assign vif.PRDATA = prdata; assign vif.PREADY = pready;
  assign vif.PSLVERR = pslverr;

  task automatic tick(int n = 1); repeat (n) @(posedge clk); #1; endtask
  // PADDR va PWRITE giu gia tri sau transfer (khuyen nghi IHI 0024C 3.1.2)
  task automatic idle(); psel = 0; penable = 0; pstrb = 0; pslverr = 0; pready = 1; endtask
  task automatic do_reset(); idle(); rstn = 0; tick(2); rstn = 1; tick(2); endtask

  // Transfer hop le voi 'waits' wait state
  task automatic xfer(bit wr, logic [31:0] a, int waits = 0);
    psel = 1; penable = 0; pwrite = wr; paddr = a; pwdata = a ^ 32'h5A5A_5A5A; pstrb = wr ? 4'hF : 4'h0; pprot = 3'b010;
    tick();
    penable = 1; pready = (waits == 0);
    repeat (waits) begin tick(); end
    pready = 1; prdata = ~a;
    tick();
    idle();
  endtask

  // Bat dau ACCESS co cho (SETUP + mot chu ky ACCESS voi PREADY=0)
  task automatic waited_access(bit wr);
    psel = 1; penable = 0; pwrite = wr; paddr = 32'h40; pwdata = 32'h1234_5678; pstrb = wr ? 4'hF : 0; pprot = 0;
    tick();
    penable = 1; pready = 0;
    tick();
  endtask

  task automatic scenario(string name);
    `uvm_info("SELFTEST", {"scenario: ", name}, UVM_LOW)
  endtask

  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "*", "vif", vif);
    run_test();
  end

  initial begin
    static uvm_event done = uvm_event_pool::get_global("selftest_done");
    do_reset();
    scenario("legal transfers");
    xfer(1, 32'h10); xfer(0, 32'h10); xfer(1, 32'h20, 2); xfer(0, 32'h20, 3);
    // lien tiep: SETUP tiep theo ngay sau ACCESS vua xong
    psel = 1; pwrite = 1; paddr = 32'h30; pstrb = 4'hF; tick(); penable = 1; tick();
    penable = 0; paddr = 32'h34; tick(); penable = 1; tick(); idle(); tick(2);

    scenario("SETUP_TO_ACCESS");          psel = 1; paddr = 32'h50; tick(); tick(); do_reset();
    scenario("PENABLE_SETUP_DEASSERT");   psel = 1; penable = 1; paddr = 32'h50; tick(); do_reset();
    scenario("TRANSFER_ABORTED");         waited_access(1); idle(); tick(); do_reset();
    scenario("PENABLE_ONE_CYCLE");        xfer(1, 32'h60); psel = 0; penable = 1; tick(); do_reset();
    scenario("PADDR_STABLE_IN_ACCESS");   waited_access(1); paddr = 32'h44; pready = 1; tick(); do_reset();
    scenario("PWRITE_STABLE_IN_ACCESS");  waited_access(1); pwrite = 0; pstrb = 0; pready = 1; tick(); do_reset();
    scenario("PWDATA_STABLE_IN_ACCESS");  waited_access(1); pwdata = 32'hFFFF_0000; pready = 1; tick(); do_reset();
    scenario("PPROT_STABLE_IN_ACCESS");   waited_access(1); pprot = 3'b111; pready = 1; tick(); do_reset();
    scenario("PSTRB_STABLE_IN_ACCESS");   waited_access(1); pstrb = 4'h3; pready = 1; tick(); do_reset();
    scenario("PADDR_STABLE SETUP->ACCESS"); psel = 1; pwrite = 1; paddr = 32'h50; pstrb = 4'hF; tick(); penable = 1; paddr = 32'h54; tick(); do_reset();
    scenario("IDLE_ADDR_HOLD");           xfer(1, 32'h70); paddr = 32'h74; tick(); do_reset();
    scenario("PSTRB_READ_ZERO");          psel = 1; pwrite = 0; pstrb = 4'hF; tick(); penable = 1; tick(); do_reset();
    scenario("PADDR_ALIGNMENT");          xfer(1, 32'h0000_0002); do_reset();
    scenario("PSLVERR_OUTSIDE_ACCESS");   pslverr = 1; tick(); do_reset();
    scenario("PSLVERR_BEFORE_PREADY");    waited_access(1); pslverr = 1; tick(); pready = 1; tick(); do_reset();
    scenario("PREADY_TIMEOUT");           waited_access(0); tick(10); do_reset();
    scenario("RESET_VALUES");             rstn = 0; psel = 1; penable = 1; tick(3); do_reset();
    scenario("NO_X_PSEL");                psel = 1'bx; tick(); do_reset();
    scenario("NO_X_PENABLE");             penable = 1'bx; tick(); do_reset();
    scenario("NO_X_PADDR/PWRITE/PPROT");  psel = 1; paddr = 'x; pwrite = 1'bx; pprot = 'x; tick(); do_reset();
    scenario("NO_X_PWDATA/PSTRB");        psel = 1; pwrite = 1; pwdata = 'x; pstrb = 'x; tick(); do_reset();
    scenario("NO_X_PREADY");              psel = 1; tick(); penable = 1; pready = 1'bx; tick(); do_reset();
    // truong hop am: lenh doc loi duoc tra du lieu khong hop le, NO_X_PRDATA phai im lang
    begin
      automatic int unsigned n0 = apb_checker_selftest::inst.chk.rule_count("NO_X_PRDATA");
      scenario("legal: read error with invalid PRDATA"); psel = 1; pwrite = 0; paddr = 32'h80; tick(); penable = 1; pready = 1; prdata = 'x; pslverr = 1; tick(); idle(); prdata = 0; tick(); do_reset();
      if (apb_checker_selftest::inst.chk.rule_count("NO_X_PRDATA") != n0)
        `uvm_error("SELFTEST_FALSE_POSITIVE", "NO_X_PRDATA reported for a read that completed with PSLVERR")
    end
    scenario("NO_X_PRDATA/PSLVERR");      psel = 1; pwrite = 0; tick(); penable = 1; pready = 1; prdata = 'x; pslverr = 1'bx; tick(); do_reset();
    tick(5);
    // checker APB3 cung ap dung cac rule PSLVERR
    if (apb_checker_selftest::inst.chk3.rule_count("PSLVERR_OUTSIDE_ACCESS") == 0 ||
        apb_checker_selftest::inst.chk3.rule_count("NO_X_PSLVERR") == 0)
      `uvm_error("SELFTEST_MISS", "PSLVERR rules not applied by the APB3 checker")
    done.trigger();
  end
  // UVM test: tu tao checker rieng va khai bao moi rule la loi
  // mong doi.
  class apb_checker_selftest extends uvm_test;
    `uvm_component_utils(apb_checker_selftest)
    static apb_checker_selftest inst;
    apb_agent_cfg        cfg, cfg3;
    apb_protocol_checker chk, chk3;

    function new(string name = "apb_checker_selftest", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      inst = this;
      uvm_config_db#(string)::set(null, "*", "vip_expect", `APB_SELFTEST_RULES);
      uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
      cfg = apb_agent_cfg::type_id::create("cfg");
      cfg.pready_timeout = 8;      // checker tim bus qua cfg.resolve_vif ("vif")
      uvm_config_db#(apb_agent_cfg)::set(this, "chk", "cfg", cfg);
      chk = apb_protocol_checker::type_id::create("chk", this);
      // checker thu hai tren cung bus, cau hinh APB3 voi bus du lieu 64 bit: APB_BUS_WIDTH, va
      // cac rule PSLVERR cung ap dung cho APB3
      cfg3 = apb_agent_cfg::type_id::create("cfg3");
      cfg3.apb_version    = APB3;
      cfg3.data_width     = 64;
      cfg3.pready_timeout = 8;
      uvm_config_db#(apb_agent_cfg)::set(this, "chk3", "cfg", cfg3);
      chk3 = apb_protocol_checker::type_id::create("chk3", this);
      vip_expect_monitor::install(this);
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      uvm_event_pool::get_global("selftest_done").wait_trigger();
      phase.drop_objection(this);
    endtask
  endclass
endmodule
