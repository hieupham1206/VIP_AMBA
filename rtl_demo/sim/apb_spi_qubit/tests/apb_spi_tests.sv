// Cac test cho APB SPI cua qubitroics.

`ifndef APB_SPI_TESTS_SV
`define APB_SPI_TESTS_SV
`include "apb_base_test.sv"

class apb_spi_base_test extends apb_base_test;
  `uvm_component_utils(apb_spi_base_test)
  function new(string name = "apb_spi_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction

  // Thanh ghi 8 bit tren byte lane 0
  task write8(bit [31:0] addr, bit [7:0] data);
    write_reg(addr, {24'b0, data}, 4'h1);
  endtask

  task read8(bit [31:0] addr, output logic [7:0] data);
    logic [31:0] d;
    read_reg(addr, d);
    data = d[7:0];
  endtask
endclass

// Thanh ghi control va baud rate
class apb_spi_basic_test extends apb_spi_base_test;
  `uvm_component_utils(apb_spi_basic_test)
  function new(string name = "apb_spi_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write8(32'h0000_0000, 8'h05);
    check_reg(32'h0000_0000, 32'h05, 32'hFF);
    write8(32'h0000_0008, 8'h12);
    check_reg(32'h0000_0008, 8'h12 & 8'b0111_0111, 32'hFF);   // cac bit reserved doc ra 0
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Che do master, dich ra mot byte, doc lai status va data
class apb_spi_txrx_test extends apb_spi_base_test;
  `uvm_component_utils(apb_spi_txrx_test)
  function new(string name = "apb_spi_txrx_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [7:0] rdata;
    phase.raise_objection(this);
    write8(32'h0000_0000, 8'h54);   // CR1: SPE, MSTR, CPHA
    write8(32'h0000_0004, 8'h10);   // CR2: MODFEN
    write8(32'h0000_0008, 8'h01);   // baud rate
    read8(32'h0000_000C, rdata);
    `uvm_info(get_type_name(), $sformatf("Initial SPI_SR: 0x%02h", rdata), UVM_LOW)
    write8(32'h0000_0014, 8'hA5);   // DR: bat dau transfer
    #800ns;
    read8(32'h0000_000C, rdata);
    `uvm_info(get_type_name(), $sformatf("Post-transfer SPI_SR: 0x%02h", rdata), UVM_LOW)
    read8(32'h0000_0014, rdata);
    `uvm_info(get_type_name(), $sformatf("SPI_DR read back: 0x%02h", rdata), UVM_LOW)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Cac che do clock polarity / phase, hai transfer, dia chi mac dinh
class apb_spi_modes_test extends apb_spi_base_test;
  `uvm_component_utils(apb_spi_modes_test)
  function new(string name = "apb_spi_modes_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [7:0] rdata;
    phase.raise_objection(this);
    write8(32'h0000_0000, 8'h58);   // CPOL = 1, CPHA = 0
    read8(32'h0000_0000, rdata);
    `uvm_info(get_type_name(), $sformatf("CR1 mode 8'h58 reads: 0x%02h", rdata), UVM_LOW)
    write8(32'h0000_0000, 8'h5C);   // CPOL = 1, CPHA = 1
    read8(32'h0000_0000, rdata);
    `uvm_info(get_type_name(), $sformatf("CR1 mode 8'h5C reads: 0x%02h", rdata), UVM_LOW)
    write8(32'h0000_0014, 8'h55);
    #600ns;
    read8(32'h0000_0014, rdata);
    write8(32'h0000_0014, 8'hAA);
    #600ns;
    read8(32'h0000_0014, rdata);
    read8(32'h0000_0010, rdata);
    `uvm_info(get_type_name(), $sformatf("Default address 0x10 reads: 0x%02h", rdata), UVM_LOW)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
