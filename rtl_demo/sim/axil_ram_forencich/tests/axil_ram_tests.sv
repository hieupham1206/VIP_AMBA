// Cac test cho axil_ram cua A. Forencich.
// axil_ram bat BVALID ngay trong chu ky handshake AW/W va RVALID ngay trong
// chu ky handshake AR (A3.3.1). axil_ram_same_cycle_test bao loi nay; cac
// test khac waive ba rule nay de kiem tra phan con lai cua thiet ke.
`ifndef AXIL_RAM_TESTS_SV
`define AXIL_RAM_TESTS_SV
`include "axi_base_test.sv"

class axil_ram_test_base extends axi_base_test;
  `uvm_component_utils(axil_ram_test_base)
  bit waive_same_cycle = 1;
  function new(string name = "axil_ram_test_base", uvm_component parent = null); super.new(name, parent); endfunction

  virtual function void build_phase(uvm_phase phase);
    if (waive_same_cycle)
      uvm_config_db#(string)::set(null, "*", "vip_waive", "B_SAME_CYCLE_AW,B_SAME_CYCLE_WLAST,R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction
endclass

class axil_ram_basic_test extends axil_ram_test_base;
  `uvm_component_utils(axil_ram_basic_test)
  function new(string name = "axil_ram_basic_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_1000, 32'hDEAD_BEEF);
    check_reg(32'h0000_1000, 32'hDEAD_BEEF);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Ghi 8 word ngau nhien, roi doc lai va so sanh
class axil_ram_random_test extends axil_ram_test_base;
  `uvm_component_utils(axil_ram_random_test)
  function new(string name = "axil_ram_random_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] golden[8];
    phase.raise_objection(this);
    #50ns;
    foreach (golden[i]) begin
      golden[i] = $urandom();
      write_reg(32'h0000_2000 + i * 4, golden[i]);
    end
    foreach (golden[i]) check_reg(32'h0000_2000 + i * 4, golden[i]);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// WSTRB: ghi byte 0 roi byte 1 len mot word da xoa -> 0x0000BBAA
class axil_ram_strobe_test extends axil_ram_test_base;
  `uvm_component_utils(axil_ram_strobe_test)
  function new(string name = "axil_ram_strobe_test", uvm_component parent = null); super.new(name, parent); endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_3000, 32'h0000_0000, 4'b1111);
    write_reg(32'h0000_3000, 32'h0000_00AA, 4'b0001);
    write_reg(32'h0000_3000, 32'h0000_BB00, 4'b0010);
    check_reg(32'h0000_3000, 32'h0000_BBAA);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Mot lenh ghi va mot lenh doc voi ca ba rule deu bat: response toi
// ngay trong chu ky handshake dia chi (va du lieu cuoi)
class axil_ram_same_cycle_test extends axil_ram_test_base;
  `uvm_component_utils(axil_ram_same_cycle_test)
  function new(string name = "axil_ram_same_cycle_test", uvm_component parent = null);
    super.new(name, parent);
    waive_same_cycle = 0;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_SAME_CYCLE_AW,B_SAME_CYCLE_WLAST,R_SAME_CYCLE_AR");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_4000, 32'h0BAD_CAFE);
    check_reg(32'h0000_4000, 32'h0BAD_CAFE);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`include "axi_generic_tests.sv"

// Cac test generic cua VIP tren RAM AXI4-Lite
class axil_ram_vip_base_test extends axil_ram_test_base;
  `uvm_component_utils(axil_ram_vip_base_test)
  function new(string name = "axil_ram_vip_base_test", uvm_component parent = null);
    super.new(name, parent);
    rand_wrap  = 0;   // AXI4-Lite: transfer INCR don
    rand_fixed = 0;
  endfunction

  virtual function void configure_topology();
    super.configure_topology();
    env_cfg.protocol = AXI4_LITE;
    env_cfg.id_width = 0;
  endfunction
endclass
`VIP_TEST_ON(axil_ram_vip_rand_test,   axi_rand_test_m,   axil_ram_vip_base_test)
`VIP_TEST_ON(axil_ram_vip_stress_test, axi_stress_test_m, axil_ram_vip_base_test)

`endif
