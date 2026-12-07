// Cac test cho axi_ram_buggy (RAM AXI4 co loi cai san).

`ifndef AXI_RAM_BUGGY_TESTS_SV
`define AXI_RAM_BUGGY_TESTS_SV

`include "axi_base_test.sv"

// Moi lenh doc cua axi_ram_buggy deu co RVALID ngay trong chu ky handshake AR
// (A3.3.1): moi test co doc deu mong doi R_SAME_CYCLE_AR.

// Test 1: du lieu doc bi sai (XOR) o 0x100-0x1FF, voi lenh doc don va
// cac beat sau cua burst doc INCR4
class axi_ram_buggy_corruption_test extends axi_base_test;
  `uvm_component_utils(axi_ram_buggy_corruption_test)
  function new(string name = "axi_ram_buggy_corruption_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL,R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0120, 32'hA5A5_A5A5);
    read_reg(32'h0000_0120, d);
    begin
      axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
      axi_master_read_seq  rd = axi_master_read_seq::type_id::create("rd");
      if (!wr.randomize() with { addr == 32'h0000_0140; len == 3; size == 2; burst == AXI_BURST_INCR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      wr.start(master_sqr());
      if (!rd.randomize() with { addr == 32'h0000_0140; len == 3; size == 2; burst == AXI_BURST_INCR; })
        `uvm_fatal(get_type_name(), "randomization failed")
      rd.start(master_sqr());
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_ram_buggy_corruption_test

// Test 2: bo qua WSTRB: ghi mot phan (byte 0) lai ghi de moi byte
class axi_ram_buggy_wstrb_test extends axi_base_test;
  `uvm_component_utils(axi_ram_buggy_wstrb_test)
  function new(string name = "axi_ram_buggy_wstrb_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL,R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0200, 32'h0000_0000, 4'b1111);
    write_reg(32'h0000_0200, 32'h1234_56AA, 4'b0001);   // scoreboard mong doi 0x000000AA
    read_reg(32'h0000_0200, d);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_ram_buggy_wstrb_test

// Test 3: SLVERR gia khi ghi vao 0x300-0x3FF (sequence ghi kiem tra
// BRESP la SLVERR; scoreboard bao response loi)
class axi_ram_buggy_slverr_test extends axi_base_test;
  `uvm_component_utils(axi_ram_buggy_slverr_test)
  function new(string name = "axi_ram_buggy_slverr_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_RESP");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_master_write_seq wr = axi_master_write_seq::type_id::create("wr");
    phase.raise_objection(this);
    #50ns;
    if (!wr.randomize() with { id == 1; addr == 32'h0000_0320; len == 0; size == 2; delay == 0;
                               data[0] == 32'hFEED_FACE; strb[0] == 4'hF;
                               chk_resp == 1; exp_resp == AXI_RESP_SLVERR; })
      `uvm_fatal(get_type_name(), "randomization failed")
    wr.start(master_sqr());
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_ram_buggy_slverr_test

// Cac burst ngoai vung dia chi co loi, ghi roi doc lai (scoreboard
// kiem tra tung byte): burst INCR 2 toi 16 beat va burst FIXED
// 4 beat, BREADY giu thap 80% va RREADY 50% so chu ky;
// loi duy nhat duoc bao la R_SAME_CYCLE_AR
class axi_ram_buggy_burst_test extends axi_base_test;
  `uvm_component_utils(axi_ram_buggy_burst_test)
  function new(string name = "axi_ram_buggy_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.master_cfg[0].bready_backpressure_pct = 80;
    env_cfg.master_cfg[0].rready_backpressure_pct = 50;
  endfunction

  task wr_rd(bit [31:0] a, int unsigned l, axi_burst_e b);
    axi_master_write_read_seq seq = axi_master_write_read_seq::type_id::create("wr_rd");
    if (!seq.randomize() with { addr == a; len == l; size == 2; burst == b; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    wr_rd(32'h0000_0000, 3,  AXI_BURST_INCR);
    wr_rd(32'h0000_0040, 15, AXI_BURST_INCR);
    wr_rd(32'h0000_0400, 1,  AXI_BURST_INCR);
    wr_rd(32'h0000_0080, 3,  AXI_BURST_FIXED);
    wr_rd(32'h0000_0600, 7,  AXI_BURST_INCR);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_ram_buggy_burst_test

// Test 4: BVALID ha truoc BREADY khi ghi vao 0x500-0x5FF (B_STABLE);
// lenh ghi do khong bao gio xong (B_RESP_TIMEOUT, 5000 chu ky). Lenh
// ghi / doc dau tien o 0x000 chay voi BREADY tu do; sau do BREADY bi giu thap
// de slave buoc phai giu BVALID
class axi_ram_buggy_bvalid_drop_test extends axi_base_test;
  `uvm_component_utils(axi_ram_buggy_bvalid_drop_test)
  function new(string name = "axi_ram_buggy_bvalid_drop_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_STABLE,B_RESP_TIMEOUT,R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'h600D_0000);
    read_reg(32'h0000_0000, d);
    env_cfg.master_cfg[0].bready_backpressure_pct = 100;
    fork
      write_reg(32'h0000_0500, 32'h5A5A_0500);   // khong bao gio xong
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_ram_buggy_bvalid_drop_test

`endif // AXI_RAM_BUGGY_TESTS_SV
