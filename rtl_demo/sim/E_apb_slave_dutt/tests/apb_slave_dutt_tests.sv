// Cac test cho slave APB cua D. Panchal (timing cua PSLVERR).

`ifndef APB_SLAVE_DUTT_TESTS_SV
`define APB_SLAVE_DUTT_TESTS_SV

class apb_slave_dutt_base_test extends apb_base_test;

  `uvm_component_utils(apb_slave_dutt_base_test)

  function new(string name = "apb_slave_dutt_base_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.has_scoreboard = 0;   // gioi han dia chi rieng
    env_cfg.data_width     = 8;   // PWDATA[7:0] / PRDATA[7:0]
  endfunction

  // ghi + doc lai mot byte, ca hai deu phai tra exp_resp
  task byte_wr_rd(bit [7:0] addr, bit [7:0] data, apb_resp_e exp_resp = APB_OKAY);
    logic [31:0] rdata;
    apb_resp_e   resp;
    write_reg(addr, data, '1, 1, exp_resp);
    read_reg_resp(addr, rdata, resp, 1, exp_resp);
    if (exp_resp == APB_OKAY && rdata[7:0] !== data)
      `uvm_error(get_type_name(), $sformatf("Data mismatch @ 0x%02h: Exp 0x%02h, Got 0x%02h", addr, data, rdata[7:0]))
  endtask

endclass : apb_slave_dutt_base_test

// Dia chi hop le 0x10, 0x20, 0x30
class apb_slave_dutt_valid_test extends apb_slave_dutt_base_test;
  `uvm_component_utils(apb_slave_dutt_valid_test)

  function new(string name = "apb_slave_dutt_valid_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    byte_wr_rd(8'h10, 8'hA5);
    byte_wr_rd(8'h20, 8'h5A);
    byte_wr_rd(8'h30, 8'h7C);
    phase.drop_objection(this);
  endtask
endclass : apb_slave_dutt_valid_test

// Dia chi ngoai vung 0x02 va 0xF8 phai tra PSLVERR. Loi can bat:
// PSLVERR bat ngoai ACCESS phase (decode error lai qua som)
class apb_slave_dutt_invalid_addr_test extends apb_slave_dutt_base_test;
  `uvm_component_utils(apb_slave_dutt_invalid_addr_test)

  function new(string name = "apb_slave_dutt_invalid_addr_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PSLVERR_OUTSIDE_ACCESS");
    // Timing cua PSLVERR chi la khuyen nghi trong IHI 0024: strict mode bao no la loi
    uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    byte_wr_rd(8'h02, 8'hEE, APB_SLVERR);
    byte_wr_rd(8'hF8, 8'hFF, APB_SLVERR);
    phase.drop_objection(this);
  endtask
endclass : apb_slave_dutt_invalid_addr_test

// Bien cua cua so hop le: 0x05 va 0xF1
class apb_slave_dutt_boundary_test extends apb_slave_dutt_base_test;
  `uvm_component_utils(apb_slave_dutt_boundary_test)

  function new(string name = "apb_slave_dutt_boundary_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    byte_wr_rd(8'h05, 8'h11);
    byte_wr_rd(8'hF1, 8'h99);
    phase.drop_objection(this);
  endtask
endclass : apb_slave_dutt_boundary_test

// Kha nang chiu vi pham giao thuc tu master: VIP master, qua callback cua
// driver, bat dau lenh ghi dau tien sau reset bang mot chu ky ACCESS khong
// co SETUP (APB_INJ_NO_SETUP). Protocol checker bao vi pham
// (PENABLE_SETUP_DEASSERT); slave, van dang IDLE, phat hien duoc, tra
// PSLVERR va o lai IDLE, cac truy cap sau do xong binh thuong. (Sau
// transfer dau tien slave khong bao gio quay ve IDLE, nen neu vi pham
// nay xay ra sau do thi no bi coi la ACCESS binh thuong.)
class apb_slave_dutt_no_setup_cb extends apb_master_driver_cb;
  `uvm_object_utils(apb_slave_dutt_no_setup_cb)
  int unsigned n_items;
  function new(string name = "apb_slave_dutt_no_setup_cb");
    super.new(name);
  endfunction
  virtual task pre_send(apb_master_driver driver, apb_seq_item item);
    n_items++;
    if (n_items == 1) begin item.inject = APB_INJ_NO_SETUP; item.delay = 1; end
  endtask
endclass

class apb_slave_dutt_protocol_error_test extends apb_slave_dutt_base_test;
  `uvm_component_utils(apb_slave_dutt_protocol_error_test)
  apb_slave_dutt_no_setup_cb cb;

  function new(string name = "apb_slave_dutt_protocol_error_test", uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PENABLE_SETUP_DEASSERT");
    super.build_phase(phase);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    cb = apb_slave_dutt_no_setup_cb::type_id::create("cb");
    uvm_callbacks#(apb_master_driver, apb_master_driver_cb)::add(env.master_agt[0].driver, cb);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] rdata;
    phase.raise_objection(this);
    write_reg(8'h40, 8'h3C);        // ACCESS khong co SETUP
    #50ns;
    byte_wr_rd(8'h10, 8'hA5);
    byte_wr_rd(8'h20, 8'h5A);
    phase.drop_objection(this);
  endtask
endclass : apb_slave_dutt_protocol_error_test

`endif // APB_SLAVE_DUTT_TESTS_SV
