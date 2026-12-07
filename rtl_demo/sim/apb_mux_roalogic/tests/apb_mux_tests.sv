// Cac test cho apb_mux cua Roa Logic (slave 0: apb_gpio o 0x0000, slave 1 o 0x1000).

`ifndef APB_MUX_TESTS_SV
`define APB_MUX_TESTS_SV
`include "apb_base_test.sv"

class apb_mux_base_test extends apb_base_test;
  `uvm_component_utils(apb_mux_base_test)
  function new(string name = "apb_mux_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction
endclass

// Ghi va doc lai qua bo mux toi slave 0 (GPIO DIR, OUT)
class apb_mux_basic_test extends apb_mux_base_test;
  `uvm_component_utils(apb_mux_basic_test)
  function new(string name = "apb_mux_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(32'h0000_0004, 32'hFFFF_FFFF);
    check_reg(32'h0000_0004, 32'hFFFF_FFFF);
    write_reg(32'h0000_0008, 32'hA5A5_1234);
    check_reg(32'h0000_0008, 32'hA5A5_1234);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Dinh tuyen: slave 1, roi quay ve slave 0. PWRITE, PADDR va PWDATA dung chung
// cho ca hai slave: ghi vao slave 1 o offset cua cac thanh ghi GPIO phai
// de GPIO (PSEL thap) giu nguyen
class apb_mux_multi_slave_test extends apb_mux_base_test;
  `uvm_component_utils(apb_mux_multi_slave_test)
  function new(string name = "apb_mux_multi_slave_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0000_0004, 32'h0000_00FF);   // GPIO DIR, OUT
    write_reg(32'h0000_0008, 32'h0000_0055);
    write_reg(32'h0000_1000, 32'h1234_5678);
    read_reg(32'h0000_1000, rdata);
    `uvm_info(get_type_name(), $sformatf("Slave 1 read back: 0x%08h", rdata), UVM_LOW)
    write_reg(32'h0000_1004, 32'hCAFE_BABE);
    read_reg(32'h0000_1004, rdata);
    `uvm_info(get_type_name(), $sformatf("Slave 1 offset 4 read back: 0x%08h", rdata), UVM_LOW)
    write_reg(32'h0000_1008, 32'hDEAD_BEEF);
    check_reg(32'h0000_0004, 32'h0000_00FF);
    check_reg(32'h0000_0008, 32'h0000_0055);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Dia chi khong co trong map (0x2000)
class apb_mux_unmapped_test extends apb_mux_base_test;
  `uvm_component_utils(apb_mux_unmapped_test)
  function new(string name = "apb_mux_unmapped_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    read_reg(32'h0000_2000, rdata);
    `uvm_info(get_type_name(), $sformatf("Unmapped address reads: 0x%08h", rdata), UVM_LOW)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
