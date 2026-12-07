// Phat hien cac loi cai san cua apb_slave_buggy.

`ifndef APB_BUGGY_SLAVE_TEST_SV
`define APB_BUGGY_SLAVE_TEST_SV

class apb_buggy_slave_test extends apb_base_test;

  `uvm_component_utils(apb_buggy_slave_test)

  function new(string name = "apb_buggy_slave_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Test chi pass khi moi loi cai san deu bi phat hien
  //   #1 doc sai du lieu  -> apb_scoreboard MISMATCH + sequence tu kiem tra
  //   #2 PSLVERR gia      -> APB_SCB_RESP
  //   #4 bo qua PSTRB     -> apb_scoreboard MISMATCH
  //   #5 PRDATA = X       -> protocol checker NO_X_PRDATA
  //   #6 PSLVERR = X      -> protocol checker NO_X_PSLVERR
  //   #3 (hai wait state o 0x20) la hanh vi APB4 hop le va khong duoc
  //   sinh ra loi nao
  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect",
      "apb_scoreboard,apb_master_write_read_seq,APB_SCB_RESP,NO_X_PRDATA,NO_X_PSLVERR");
    super.build_phase(phase);
  endfunction

  // Override: chi co master, agent slave passive
  virtual function void configure_env();
    super.configure_env();
    // Chi 1 VIP master, 1 slave passive (chi co monitor)
    env_cfg.num_masters = 1;
    env_cfg.num_slaves  = 1;
    env_cfg.has_scoreboard       = 1;
    env_cfg.has_coverage         = 1;
    env_cfg.has_checker = 1;
    env_cfg.apb_version          = APB4;
  endfunction

  // ghi + doc lai mot word, apb_master_write_read_seq tu kiem tra
  task wr_rd(bit [31:0] addr, bit [31:0] data);
    apb_master_write_read_seq seq = apb_master_write_read_seq::type_id::create("wr_rd");
    if (!seq.randomize() with { addr == local::addr; data == local::data; })
      `uvm_fatal(get_type_name(), "randomization failed")
    seq.start(master_sqr());
  endtask

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    apb_master_random_seq rand_seq;

    phase.raise_objection(this);

    // vung binh thuong (0x00-0x0F): khong loi
    for (int i = 0; i < 4; i++) wr_rd(i * 4, 32'hAAAA_0000 + i);

    // loi 1: du lieu doc sai o 0x10-0x1F (scoreboard va sequence bat)
    for (int i = 0; i < 4; i++) wr_rd(32'h10 + i * 4, 32'hBBBB_0000 + i);

    // hanh vi 3: them wait state o 0x20, hop le
    wr_rd(32'h20, 32'hCCCC_DDDD);

    // loi 2: PSLVERR khi ghi vao 0x30-0x3F (APB_SCB_RESP)
    for (int i = 0; i < 4; i++) write_reg(32'h30 + i * 4, 32'hDDDD_0000 + i);
    for (int i = 0; i < 4; i++) read_reg(32'h30 + i * 4, rdata);

    // loi 4: bo qua PSTRB; scoreboard mong doi 0xFF22FF44, RTL
    // ghi moi byte (0x11223344)
    write_reg(32'h40, 32'hFF00_FF00);
    write_reg(32'h40, 32'h1122_3344, 4'b0101);
    read_reg(32'h40, rdata);

    // loi 5: PRDATA = X o 0x50 (NO_X_PRDATA)
    read_reg(32'h50, rdata);

    // loi 6: PSLVERR = X o 0x60 (NO_X_PSLVERR)
    write_reg(32'h60, 32'hAABB_CCDD);

    // traffic ngau nhien tren cung vung
    rand_seq = apb_master_random_seq::type_id::create("rand_seq");
    if (!rand_seq.randomize() with { num_trans == 30; addr_lo == 0; addr_hi == 32'hFF; })
      `uvm_fatal(get_type_name(), "randomization failed")
    rand_seq.start(master_sqr());

    #200;
    phase.drop_objection(this);
  endtask

endclass : apb_buggy_slave_test

`endif // APB_BUGGY_SLAVE_TEST_SV