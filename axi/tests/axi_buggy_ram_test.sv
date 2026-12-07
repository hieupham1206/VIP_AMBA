`ifndef AXI_BUGGY_RAM_TEST_SV
`define AXI_BUGGY_RAM_TEST_SV

// Cac loi cai san cua axi_ram_buggy (chay voi +AXI_DUT=BUGGY)
// Moi loi cai san trong axi_ram_buggy.sv co mot kich ban directed:
//   Loi #1 du lieu doc sai 0x100-0x1FF       -> scoreboard  [SCB_FAIL]
//   Loi #2 bo qua WSTRB                      -> scoreboard  [SCB_FAIL]
//   Loi #3 SLVERR gia 0x300-0x3FF            -> scoreboard  [SCB_RESP]
//   Loi #4 BVALID ha khi chua co BREADY      -> checker     [B_STABLE]
//   Loi #5 (khong co y cai, checker tim ra) RVALID len ngay trong chu ky
//          handshake AR (A3.3.1)             -> checker     [R_SAME_CYCLE_AR]
// Test khai bao cac loi nay la loi mong doi: chi PASS khi tat ca
// deu bi phat hien va khong co loi nao khac.
class axi_buggy_ram_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_buggy_ram_seq)

  function new(string name = "axi_buggy_ram_seq");
    super.new(name);
  endfunction

  // ghi / doc word mot beat qua cac sequence thao tac
  task do_write(bit [31:0] a, bit [31:0] d, bit [3:0] s = 4'hF);
    axi_master_write_seq wr;
    `uvm_do_with(wr, { addr == a; len == 0; size == 2; data[0] == d; strb[0] == s; delay == 0; })
  endtask

  task do_read(bit [31:0] a);
    axi_master_read_seq rd;
    `uvm_do_with(rd, { addr == a; len == 0; size == 2; delay == 0; })
  endtask

  task body();
    `uvm_info("BUGGY_RAM", "Bug #1: read-data corruption window 0x100-0x1FF", UVM_NONE)
    do_write(32'h0000_0120, 32'h1234_5678);
    do_read (32'h0000_0120);
    `uvm_info("BUGGY_RAM", "Bug #2: partial write (WSTRB=0001) must keep upper bytes", UVM_NONE)
    do_write(32'h0000_0200, 32'hAABB_CCDD);
    do_write(32'h0000_0200, 32'h0000_00EE, 4'b0001);
    do_read (32'h0000_0200);
    `uvm_info("BUGGY_RAM", "Bug #3: write to 0x300-0x3FF must return OKAY", UVM_NONE)
    do_write(32'h0000_0340, 32'hCAFE_F00D);
    // Loi #4: phat lenh ghi khong doi response, trong luc master
    // giu back-pressure tren B: BVALID phai giu cho toi khi co BREADY
    `uvm_info("BUGGY_RAM", "Bug #4: BVALID must be held until BREADY (back-pressure enabled)", UVM_NONE)
    set_response_queue_error_report_disabled(1);
    for (int i = 0; i < 8; i++) begin
      req = new_item("wr_b");
      start_item(req);
      if (!req.randomize() with {
        direction == AXI_WRITE; addr == 32'h0000_0500 + 4*i; len == 0; size == 2; burst == AXI_BURST_INCR;
        data[0] == 32'h5000_0000 + i; strb[0] == 4'hF; delay == 0;
      }) `uvm_fatal("SEQ", "Randomization failed")
      finish_item(req);
      #200ns;
    end
  endtask
endclass : axi_buggy_ram_seq

class axi_buggy_ram_test extends axi_base_test;
  `uvm_component_utils(axi_buggy_ram_test)

  function new(string name = "axi_buggy_ram_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    // Loi #4 ha BVALID truoc handshake: response cua cac lenh ghi do khong bao gio toi
    // master, nen cuoi test chung van outstanding (EOS_WRITE_OUTSTANDING)
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL,SCB_RESP,B_STABLE,R_SAME_CYCLE_AR,EOS_WRITE_OUTSTANDING");
    super.build_phase(phase);
    // Can back-pressure BREADY de lo ra loi #4
    env_cfg.master_cfg[0].bready_backpressure_pct = 60;
  endfunction

  task run_phase(uvm_phase phase);
    axi_buggy_ram_seq seq = axi_buggy_ram_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(master_sqr());
    #200ns;
    phase.drop_objection(this);
  endtask
endclass : axi_buggy_ram_test

`endif
