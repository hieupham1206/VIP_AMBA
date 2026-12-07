// Cac test cho slave AHB-Lite cua S. Yadav (HWDATA bi lay mau o address phase).

`ifndef AHB_SLAVE_YADAV_TESTS_SV
`define AHB_SLAVE_YADAV_TESTS_SV

// Test 1: ghi don roi doc lai: du lieu luu khong phai du lieu da ghi
class ahb_slave_yadav_phase_bug_test extends ahb_base_test;
  `uvm_component_utils(ahb_slave_yadav_phase_bug_test)

  function new(string name = "ahb_slave_yadav_phase_bug_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'hCAFE_BABE);
    #50ns;
    send_read(32'h0000_0000);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_slave_yadav_phase_bug_test

// Test 2: hai lenh ghi pipeline ghi de len nhau
class ahb_slave_yadav_pipeline_crosstalk_test extends ahb_base_test;
  `uvm_component_utils(ahb_slave_yadav_pipeline_crosstalk_test)

  function new(string name = "ahb_slave_yadav_pipeline_crosstalk_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'h1111_1111);
    write_reg(32'h0000_0004, 32'h2222_2222);
    #50ns;
    send_read(32'h0000_0000);
    send_read(32'h0000_0004);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_slave_yadav_pipeline_crosstalk_test

// Toan bo register map: REG2 (0x08), REG3 (0x0C) va mot dia chi ngoai
// map (0x10, ghi bi bo qua, doc ra 0). Do loi lech phase, REG2 / REG3
// luu du lieu cua transfer truoc, con 0x10 doc ra 0 thay vi
// gia tri da ghi (SCB_DATA_MISMATCH)
class ahb_slave_yadav_regmap_test extends ahb_base_test;
  `uvm_component_utils(ahb_slave_yadav_regmap_test)
  function new(string name = "ahb_slave_yadav_regmap_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0008, 32'h3333_3333);
    write_reg(32'h0000_000C, 32'h4444_4444);
    write_reg(32'h0000_0010, 32'h5555_5555);
    send_read(32'h0000_0008);
    send_read(32'h0000_000C);
    send_read(32'h0000_0010);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : ahb_slave_yadav_regmap_test

`endif // AHB_SLAVE_YADAV_TESTS_SV
