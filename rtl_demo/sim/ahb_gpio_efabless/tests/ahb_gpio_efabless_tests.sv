// Cac test cho EF_GPIO8_AHBL cua Efabless.
`ifndef AHB_GPIO_EFABLESS_TESTS_SV
`define AHB_GPIO_EFABLESS_TESTS_SV
`include "ahb_base_test.sv"

// Ghi va doc lai DIR (0x08) va DATAO (0x04)
class ahb_gpio_efabless_basic_test extends ahb_base_test;
  `uvm_component_utils(ahb_gpio_efabless_basic_test)
  function new(string name = "ahb_gpio_efabless_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0008, 32'h0000_00FF);
    write_reg(32'h0004, 32'h0000_00A5);
    send_read(32'h0004);
    send_read(32'h0008);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Quet direction / data, doc thanh ghi input
class ahb_gpio_efabless_dir_test extends ahb_base_test;
  `uvm_component_utils(ahb_gpio_efabless_dir_test)
  function new(string name = "ahb_gpio_efabless_dir_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0008, 32'h0000_0055);   // DIR
    write_reg(32'h0004, 32'h0000_00AA);   // DATAO
    send_read(32'h0000);                  // DATAI
    write_reg(32'h0008, 32'h0000_00AA);
    send_read(32'h0004);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Interrupt mask, status raw / masked, clear, clock gate
class ahb_gpio_efabless_irq_test extends ahb_base_test;
  `uvm_component_utils(ahb_gpio_efabless_irq_test)
  function new(string name = "ahb_gpio_efabless_irq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'hFF00, 32'h0000_00FF);   // IM (doc/ghi: scoreboard so sanh)
    send_read(32'hFF00);
    write_reg(32'hFF10, 32'h0000_0001);   // GCLK
    send_read(32'hFF08);                  // RIS
    send_read(32'hFF04);                  // MIS
    write_reg(32'hFF0C, 32'h0000_00FF);   // IC
    send_read(32'hFF08);                  // RIS sau khi clear (status, khong so sanh)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
