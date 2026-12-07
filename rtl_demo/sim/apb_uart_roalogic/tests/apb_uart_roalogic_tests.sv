// Cac test cho apb_uart16550 cua Roa Logic.

`ifndef APB_UART_ROALOGIC_TESTS_SV
`define APB_UART_ROALOGIC_TESTS_SV
`include "apb_base_test.sv"

class apb_uart_roalogic_base_test extends apb_base_test;
  `uvm_component_utils(apb_uart_roalogic_base_test)
  function new(string name = "apb_uart_roalogic_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction
endclass

// Ghi / doc lai thanh ghi scratch
class apb_uart_roalogic_basic_test extends apb_uart_roalogic_base_test;
  `uvm_component_utils(apb_uart_roalogic_basic_test)
  function new(string name = "apb_uart_roalogic_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(32'h0000_001C, 32'h0000_00A5);  check_reg(32'h0000_001C, 32'hA5, 32'hFF);
    write_reg(32'h0000_001C, 32'h0000_005A);  check_reg(32'h0000_001C, 32'h5A, 32'hFF);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Divisor latch (DLAB) va line control
class apb_uart_roalogic_baud_test extends apb_uart_roalogic_base_test;
  `uvm_component_utils(apb_uart_roalogic_baud_test)
  function new(string name = "apb_uart_roalogic_baud_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0000_000C, 32'h0000_0083);   // LCR: 8N1, DLAB = 1
    write_reg(32'h0000_0000, 32'h0000_0001);   // DLL
    read_reg(32'h0000_0000, rdata);
    `uvm_info(get_type_name(), $sformatf("DLL read back: 0x%02h", rdata[7:0]), UVM_LOW)
    write_reg(32'h0000_0004, 32'h0000_0000);   // DLM
    read_reg(32'h0000_0004, rdata);
    `uvm_info(get_type_name(), $sformatf("DLM read back: 0x%02h", rdata[7:0]), UVM_LOW)
    write_reg(32'h0000_000C, 32'h0000_0003);   // LCR: 8N1, DLAB = 0
    check_reg(32'h0000_000C, 32'h03, 32'hFF);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass

// Truyen hai byte qua loopback
class apb_uart_roalogic_loopback_test extends apb_uart_roalogic_base_test;
  `uvm_component_utils(apb_uart_roalogic_loopback_test)
  function new(string name = "apb_uart_roalogic_loopback_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // doc byte nhan duoc neu LSR.DR dang bat
  task read_rx(string what);
    logic [31:0] lsr, rbr;
    read_reg(32'h0000_0014, lsr);
    if (lsr[0]) begin
      read_reg(32'h0000_0000, rbr);
      `uvm_info(get_type_name(), $sformatf("RBR received %s: 0x%02h", what, rbr[7:0]), UVM_LOW)
    end
  endtask

  virtual task run_phase(uvm_phase phase);
    logic [31:0] lsr;
    phase.raise_objection(this);
    write_reg(32'h0000_000C, 32'h0000_0083);   // DLAB = 1
    write_reg(32'h0000_0000, 32'h0000_0001);   // DLL = 1
    write_reg(32'h0000_0004, 32'h0000_0000);   // DLM = 0
    write_reg(32'h0000_000C, 32'h0000_0003);   // 8N1, DLAB = 0
    write_reg(32'h0000_0008, 32'h0000_0007);   // FCR: bat va reset cac FIFO
    write_reg(32'h0000_0004, 32'h0000_0003);   // IER: RDA + THRE
    write_reg(32'h0000_0000, 32'h0000_00A5);   // THR
    #3000ns;
    read_reg(32'h0000_0014, lsr);
    `uvm_info(get_type_name(), $sformatf("LSR status: 0x%02h", lsr[7:0]), UVM_LOW)
    if (lsr[0]) begin
      logic [31:0] rbr;
      read_reg(32'h0000_0000, rbr);
      `uvm_info(get_type_name(), $sformatf("RBR received data: 0x%02h", rbr[7:0]), UVM_LOW)
    end else begin
      #2000ns;
      read_rx("data");
    end
    write_reg(32'h0000_0000, 32'h0000_003C);
    #3000ns;
    read_rx("2nd data");
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Modem control / status va interrupt identification
class apb_uart_roalogic_modem_test extends apb_uart_roalogic_base_test;
  `uvm_component_utils(apb_uart_roalogic_modem_test)
  function new(string name = "apb_uart_roalogic_modem_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(32'h0000_0010, 32'h0000_0010);   // MCR: loopback
    read_reg(32'h0000_0010, rdata);
    `uvm_info(get_type_name(), $sformatf("MCR reads: 0x%02h", rdata[7:0]), UVM_LOW)
    read_reg(32'h0000_0018, rdata);            // MSR
    `uvm_info(get_type_name(), $sformatf("MSR reads: 0x%02h", rdata[7:0]), UVM_LOW)
    read_reg(32'h0000_0008, rdata);            // IIR
    `uvm_info(get_type_name(), $sformatf("IIR reads: 0x%02h", rdata[7:0]), UVM_LOW)
    #50ns;
    phase.drop_objection(this);
  endtask
endclass
`endif
