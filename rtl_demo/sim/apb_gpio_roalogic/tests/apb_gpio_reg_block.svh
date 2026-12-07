// Register model cua apb_gpio cua Roa Logic.

`ifndef APB_GPIO_REG_BLOCK_SVH
`define APB_GPIO_REG_BLOCK_SVH

class apb_gpio_reg extends uvm_reg;
  `uvm_object_utils(apb_gpio_reg)
  rand uvm_reg_field value;
  string access    = "RW";
  bit    volatile  = 0;
  bit    has_reset = 1;

  function new(string name = "apb_gpio_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    value = uvm_reg_field::type_id::create("value");
    value.configure(this, 32, 0, access, volatile, 32'h0, has_reset, 1, 1);
  endfunction
endclass

class apb_gpio_reg_block extends uvm_reg_block;
  `uvm_object_utils(apb_gpio_reg_block)

  rand apb_gpio_reg mode, dir, out, in, tr_type, tr_lvl0, tr_lvl1, tr_stat, irq_ena;

  function new(string name = "apb_gpio_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction

  function apb_gpio_reg add(string name, uvm_reg_addr_t offset, string access = "RW",
                            bit volatile = 0, bit has_reset = 1);
    apb_gpio_reg r = apb_gpio_reg::type_id::create(name);
    r.access = access;  r.volatile = volatile;  r.has_reset = has_reset;
    r.configure(this);
    r.build();
    default_map.add_reg(r, offset, (access == "RO") ? "RO" : "RW");
    return r;
  endfunction

  virtual function void build(uvm_reg_addr_t base_addr);
    default_map = create_map("map", base_addr, 4, UVM_LITTLE_ENDIAN);
    mode    = add("MODE",    'h00);
    dir     = add("DIR",     'h04);
    out     = add("OUT",     'h08);
    in      = add("IN",      'h0C, "RO",  1, 0);
    tr_type = add("TR_TYPE", 'h10);
    tr_lvl0 = add("TR_LVL0", 'h14);
    tr_lvl1 = add("TR_LVL1", 'h18);
    tr_stat = add("TR_STAT", 'h1C, "W1C", 1);
    irq_ena = add("IRQ_ENA", 'h20);
    lock_model();
  endfunction
endclass

`endif
