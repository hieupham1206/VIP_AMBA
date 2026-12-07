// Cac test cho bridge ahb_2_apb cua Lattice.

`ifndef LATTICE_AHB2APB_TESTS_SV
`define LATTICE_AHB2APB_TESTS_SV

class lattice_ahb2apb_base_test extends ahb_base_test;
  `uvm_component_utils(lattice_ahb2apb_base_test)

  apb_pkg::apb_env_cfg apb_cfg;
  apb_pkg::apb_env     apb_e;

  function new(string name = "lattice_ahb2apb_base_test", uvm_component parent = null);
    super.new(name, parent);
    // bridge duoc sinh ra co cong APB3 (khong co PSTRB): chi transfer word
    // trong cac test random generic (xem lattice_ahb2apb_subword_test)
    min_xfer_bytes = 4;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // Phia APB: monitor + slave memory active tren bus sau bridge (APB3)
    apb_cfg = apb_pkg::apb_env_cfg::type_id::create("apb_cfg");
    apb_cfg.configure();
    apb_cfg.apb_version = apb_pkg::APB3;
    apb_cfg.master_cfg[0].is_active = UVM_PASSIVE;
    apb_cfg.slave_cfg[0].is_active  = UVM_ACTIVE;
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif_slave_0", apb_cfg.master_cfg[0].vif))
      `uvm_error("TEST", "Cannot find apb_vif_slave_0 for APB VIP")
    apb_cfg.slave_cfg[0].vif = apb_cfg.master_cfg[0].vif;
    uvm_config_db#(apb_pkg::apb_env_cfg)::set(this, "apb_e", "cfg", apb_cfg);
    apb_e = apb_pkg::apb_env::type_id::create("apb_e", this);
  endfunction
endclass

// Ghi va doc lai ba word qua bridge
class lattice_ahb2apb_basic_test extends lattice_ahb2apb_base_test;
  `uvm_component_utils(lattice_ahb2apb_basic_test)
  function new(string name = "lattice_ahb2apb_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'hDEAD_BEEF);  send_read(32'h0000_0000);
    write_reg(32'h0000_0004, 32'hCAFE_BABE);  send_read(32'h0000_0004);
    write_reg(32'h0000_0010, 32'h1234_5678);  send_read(32'h0000_0010);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// 8 lenh ghi pipeline, roi 8 lenh doc pipeline
class lattice_ahb2apb_pipelined_test extends lattice_ahb2apb_base_test;
  `uvm_component_utils(lattice_ahb2apb_pipelined_test)
  function new(string name = "lattice_ahb2apb_pipelined_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 8; i++) write_reg(i * 4, 32'hA000_0000 + i);
    for (int i = 0; i < 8; i++) send_read(i * 4);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// 20 cap ghi / doc lai ngau nhien trong 256 byte dau
class lattice_ahb2apb_random_test extends lattice_ahb2apb_base_test;
  `uvm_component_utils(lattice_ahb2apb_random_test)
  function new(string name = "lattice_ahb2apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 20; i++) begin
      bit [31:0] a = $urandom_range(0, 63) * 4;
      write_reg(a, $urandom());
      send_read(a);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// Cac test generic cua VIP AHB chay tren testbench nay
`include "ahb_generic_tests.sv"
`VIP_TEST_ON(lattice_ahb2apb_stress_test,     ahb_stress_test_m,     lattice_ahb2apb_base_test)
`VIP_TEST_ON(lattice_ahb2apb_error_resp_test, ahb_error_resp_test_m, lattice_ahb2apb_base_test)
`VIP_TEST_ON(lattice_ahb2apb_addr_sweep_test, ahb_addr_sweep_test_m, lattice_ahb2apb_base_test)

// Test bat loi: ghi mot byte ben trong mot word. Bridge duoc sinh ra co
// cong APB3 (khong co PSTRB); no bien lenh ghi byte AHB thanh lenh ghi APB ca word
// tai dia chi byte, byte nam o lane 0 va cac lane khac bang 0, nen slave
// APB3 chuan ghi de len cac byte ben canh va word doc lai khac word da ghi
// (SCB_DATA_MISMATCH). Scoreboard APB tat: mo hinh theo word cua no
// khong ap dung cho cac transfer nay
class lattice_ahb2apb_subword_test extends lattice_ahb2apb_base_test;
  `uvm_component_utils(lattice_ahb2apb_subword_test)
  function new(string name = "lattice_ahb2apb_subword_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_DATA_MISMATCH");
    super.build_phase(phase);
    apb_cfg.has_scoreboard = 0;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    // moi byte lane va ca hai lane halfword, moi cai kem mot lenh doc
    // ca word (cac byte ben canh phai giu nguyen)
    for (int i = 0; i < 4; i++) begin
      write_reg(32'h0000_0100 + i * 4, 32'h1122_3344);
      write_reg(32'h0000_0100 + i * 5, 32'hA5 << (i * 8), AHB_SIZE_8);
      send_read(32'h0000_0100 + i * 4);
    end
    for (int i = 0; i < 2; i++) begin
      write_reg(32'h0000_0110 + i * 4, 32'h1122_3344);
      write_reg(32'h0000_0110 + i * 6, 32'h5AA5 << (i * 16), AHB_SIZE_16);
      send_read(32'h0000_0110 + i * 4);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
