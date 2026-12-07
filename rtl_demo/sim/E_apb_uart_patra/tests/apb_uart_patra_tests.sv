// Cac test cho slave APB UART cua D. Patra (PSLVERR tinh o SETUP).

`ifndef APB_UART_PATRA_TESTS_SV
`define APB_UART_PATRA_TESTS_SV

class apb_uart_patra_base_test extends apb_base_test;
  `uvm_component_utils(apb_uart_patra_base_test)

  function new(string name = "apb_uart_patra_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;
  endfunction
endclass : apb_uart_patra_base_test

// Truy cap thanh ghi hop le: TX FIFO, control, status
class apb_uart_patra_reg_access_test extends apb_uart_patra_base_test;
  `uvm_component_utils(apb_uart_patra_reg_access_test)

  function new(string name = "apb_uart_patra_reg_access_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'h0000_0055, '1, 1, APB_OKAY);   // TX FIFO
    write_reg(32'h0000_0004, 32'h0000_003A, '1, 1, APB_OKAY);   // control
    read_reg(32'h0000_0004, rdata);
    `uvm_info(get_type_name(), $sformatf("Read UART Ctrl Reg = 0x%08h", rdata), UVM_LOW)
    read_reg(32'h0000_0008, rdata);
    `uvm_info(get_type_name(), $sformatf("Read UART Stat Reg = 0x%08h", rdata), UVM_LOW)
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : apb_uart_patra_reg_access_test

// Ghi vao thanh ghi status chi doc (0x08) va ngoai vung (0x10) phai tra
// PSLVERR. Loi can bat: PSLVERR tinh o SETUP roi chot lai, nen no
// bat ngoai ACCESS / truoc PREADY
class apb_uart_patra_slverr_oob_test extends apb_uart_patra_base_test;
  `uvm_component_utils(apb_uart_patra_slverr_oob_test)

  function new(string name = "apb_uart_patra_slverr_oob_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PSLVERR_OUTSIDE_ACCESS,PSLVERR_BEFORE_PREADY");
    // Timing cua PSLVERR chi la khuyen nghi trong IHI 0024: strict mode bao no la loi
    uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0008, 32'hDEAD_BEEF, '1, 1, APB_SLVERR);
    write_reg(32'h0000_0010, 32'hCAFE_BABE, '1, 1, APB_SLVERR);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : apb_uart_patra_slverr_oob_test

// Truy cap lien tiep vao thanh ghi control (timing cua PREADY)
class apb_uart_patra_timing_bug_test extends apb_uart_patra_base_test;
  `uvm_component_utils(apb_uart_patra_timing_bug_test)

  function new(string name = "apb_uart_patra_timing_bug_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 4; i++) begin
      write_reg(32'h0000_0004, 32'h0000_0010 + i);
      read_reg(32'h0000_0004, rdata);
      `uvm_info(get_type_name(), $sformatf("Iter %0d: Write/Read completed with rdata=0x%08h", i, rdata), UVM_LOW)
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : apb_uart_patra_timing_bug_test

`endif
