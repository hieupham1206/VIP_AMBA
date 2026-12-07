// Cac test cho apb_gpio cua Roa Logic.

`ifndef APB_GPIO_TESTS_SV
`define APB_GPIO_TESTS_SV

`include "apb_gpio_reg_block.svh"

class apb_gpio_base_test extends apb_base_test;

  `uvm_component_utils(apb_gpio_base_test)

  // Offset cac thanh ghi (can 32 bit)
  localparam bit [31:0] REG_MODE    = 32'h00;
  localparam bit [31:0] REG_DIR     = 32'h04;
  localparam bit [31:0] REG_OUT     = 32'h08;
  localparam bit [31:0] REG_IN      = 32'h0C;
  localparam bit [31:0] REG_TR_TYPE = 32'h10;
  localparam bit [31:0] REG_TR_LVL0 = 32'h14;
  localparam bit [31:0] REG_TR_LVL1 = 32'h18;
  localparam bit [31:0] REG_TR_STAT = 32'h1C;
  localparam bit [31:0] REG_IRQ_ENA = 32'h20;

  function new(string name = "apb_gpio_base_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    // hanh vi kieu thanh ghi: scoreboard kieu bo nho khong ap dung
    env_cfg.has_scoreboard = 0;
  endfunction

endclass : apb_gpio_base_test

// Direction, output va loopback (trong testbench gpio_i = gpio_o)
class apb_gpio_basic_test extends apb_gpio_base_test;
  `uvm_component_utils(apb_gpio_basic_test)

  function new(string name = "apb_gpio_basic_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(REG_DIR, 32'hFFFF_FFFF);          // tat ca la output
    check_reg(REG_DIR, 32'hFFFF_FFFF);
    write_reg(REG_OUT, 32'hA5A5_A5A5);
    check_reg(REG_OUT, 32'hA5A5_A5A5);
    #60;                                        // bo dong bo input (INPUT_STAGES = 2)
    check_reg(REG_IN, 32'hA5A5_A5A5);
    write_reg(REG_OUT, 32'h5A5A_5A5A);
    #60;
    check_reg(REG_IN, 32'h5A5A_5A5A);
    phase.drop_objection(this);
  endtask
endclass : apb_gpio_basic_test

// PSTRB cua APB4: moi lan mot byte lane, cac byte khac giu nguyen
class apb_gpio_sparse_test extends apb_gpio_base_test;
  `uvm_component_utils(apb_gpio_sparse_test)

  function new(string name = "apb_gpio_sparse_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(REG_DIR, 32'hFFFF_FFFF);
    write_reg(REG_OUT, 32'h0000_0000);
    write_reg(REG_OUT, 32'h0000_00AA, 4'b0001);
    check_reg(REG_OUT, 32'h0000_00AA);
    write_reg(REG_OUT, 32'h0000_BB00, 4'b0010);
    check_reg(REG_OUT, 32'h0000_BBAA);
    write_reg(REG_OUT, 32'h00CC_0000, 4'b0100);
    check_reg(REG_OUT, 32'h00CC_BBAA);
    write_reg(REG_OUT, 32'hDD00_0000, 4'b1000);
    check_reg(REG_OUT, 32'hDDCC_BBAA);
    phase.drop_objection(this);
  endtask
endclass : apb_gpio_sparse_test

// ghi 25 gia tri ngau nhien vao OUT roi doc lai
class apb_gpio_random_test extends apb_gpio_base_test;
  `uvm_component_utils(apb_gpio_random_test)

  function new(string name = "apb_gpio_random_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(REG_DIR, 32'hFFFF_FFFF);
    for (int i = 0; i < 25; i++) begin
      bit [31:0] v = $urandom();
      write_reg(REG_OUT, v);
      check_reg(REG_OUT, v);
    end
    phase.drop_objection(this);
  endtask
endclass : apb_gpio_random_test

// Moi thanh ghi, cau hinh trigger va status xoa khi ghi
class apb_gpio_registers_test extends apb_gpio_base_test;
  `uvm_component_utils(apb_gpio_registers_test)

  function new(string name = "apb_gpio_registers_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    write_reg(REG_MODE,    32'h0000_0055);  check_reg(REG_MODE,    32'h0000_0055);
    write_reg(REG_TR_TYPE, 32'h0000_00AA);  check_reg(REG_TR_TYPE, 32'h0000_00AA);
    write_reg(REG_TR_LVL0, 32'h0000_00F0);  check_reg(REG_TR_LVL0, 32'h0000_00F0);
    write_reg(REG_TR_LVL1, 32'h0000_000F);  check_reg(REG_TR_LVL1, 32'h0000_000F);
    write_reg(REG_IRQ_ENA, 32'h0000_00FF);  check_reg(REG_IRQ_ENA, 32'h0000_00FF);
    // gpio_o = 0 (OUT = 0), nen chan 4 va 6 (trigger muc thap) giu bit
    // status; trigger canh (chan le) va trigger muc cao van bang 0
    check_reg(REG_TR_STAT, 32'h0000_0050);
    write_reg(REG_TR_STAT, 32'hFFFF_FFFF);  // xoa khi ghi, trigger muc lai bat len
    check_reg(REG_TR_STAT, 32'h0000_0050);
    // trigger canh giu bit status cho toi khi bi xoa: chan 1
    // (push-pull, canh len) len cao qua loopback
    write_reg(REG_OUT,     32'h0000_0002);
    #100ns;
    check_reg(REG_TR_STAT, 32'h0000_0052);
    write_reg(REG_TR_STAT, 32'h0000_0000);  // ghi 0 thi status giu nguyen
    check_reg(REG_TR_STAT, 32'h0000_0052);
    write_reg(REG_TR_STAT, 32'h0000_0002);  // ghi 1 chi xoa dung bit do
    check_reg(REG_TR_STAT, 32'h0000_0050);
    #50ns;
    phase.drop_objection(this);
  endtask
endclass : apb_gpio_registers_test

// Register layer: gia tri reset (uvm_reg_hw_reset_seq), roi ghi front-door
// tung thanh ghi doc/ghi, roi kiem tra mirror tat ca
class apb_gpio_ral_test extends apb_gpio_base_test;
  `uvm_component_utils(apb_gpio_ral_test)

  apb_gpio_reg_block model;

  function new(string name = "apb_gpio_ral_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function uvm_reg_block create_regmodel();
    model = apb_gpio_reg_block::type_id::create("model");
    model.build(0);
    return model;
  endfunction

  virtual task run_phase(uvm_phase phase);
    uvm_reg_hw_reset_seq reset_seq = uvm_reg_hw_reset_seq::type_id::create("reset_seq");
    uvm_status_e st;
    uvm_reg rw_regs[$];
    phase.raise_objection(this);
    #100;
    reset_seq.model = model;
    reset_seq.start(null);
    rw_regs = '{model.mode, model.dir, model.out, model.tr_type, model.tr_lvl0, model.tr_lvl1, model.irq_ena};
    // sau moi lenh ghi deu kiem tra moi thanh ghi, nen lenh ghi nao lan
    // sang thanh ghi khac se bi phat hien
    repeat (4)
      foreach (rw_regs[i]) begin
        rw_regs[i].write(st, $urandom());
        foreach (rw_regs[j]) rw_regs[j].mirror(st, UVM_CHECK);
      end
    phase.drop_objection(this);
  endtask
endclass : apb_gpio_ral_test

`endif // APB_GPIO_TESTS_SV
