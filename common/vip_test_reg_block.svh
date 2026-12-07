// Register model nho dung cho cac test RAL cua ca ba VIP.

`ifndef VIP_TEST_REG_BLOCK_SVH
`define VIP_TEST_REG_BLOCK_SVH

class vip_test_reg extends uvm_reg;
  `uvm_object_utils(vip_test_reg)
  rand uvm_reg_field value;

  function new(string name = "vip_test_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    value = uvm_reg_field::type_id::create("value");
    value.configure(this, 32, 0, "RW", 0, 32'h0, 1, 1, 1);
  endfunction
endclass

class vip_test_reg_block extends uvm_reg_block;
  `uvm_object_utils(vip_test_reg_block)
  localparam int NUM_REGS = 8;
  rand vip_test_reg regs[NUM_REGS];

  function new(string name = "vip_test_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction

  virtual function void build(uvm_reg_addr_t base_addr);
    default_map = create_map("map", base_addr, 4, UVM_LITTLE_ENDIAN);
    foreach (regs[i]) begin
      regs[i] = vip_test_reg::type_id::create($sformatf("reg%0d", i));
      regs[i].configure(this);
      regs[i].build();
      default_map.add_reg(regs[i], i * 4, "RW");
    end
    lock_model();
  endfunction
endclass

// Ghi / doc lai / kiem tra mirror qua front-door voi gia tri ngau nhien tren moi thanh ghi
class vip_ral_rw_seq extends uvm_reg_sequence #(uvm_sequence #(uvm_reg_item));
  `uvm_object_utils(vip_ral_rw_seq)
  vip_test_reg_block model;
  int unsigned       rounds = 4;
  int unsigned       n_checked;

  function new(string name = "vip_ral_rw_seq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_status_e   st;
    uvm_reg_data_t rv;
    uvm_reg_data_t wv[vip_test_reg_block::NUM_REGS];
    for (int r = 0; r < rounds; r++) begin
      foreach (model.regs[i]) begin
        wv[i] = $urandom();
        model.regs[i].write(st, wv[i], UVM_FRONTDOOR, .parent(this));
        if (st != UVM_IS_OK) `uvm_error("RAL", $sformatf("%s write status %s", model.regs[i].get_name(), st.name()))
      end
      // so voi gia tri da ghi: khi bat auto-prediction, lenh doc cap nhat
      // mirror bang gia tri doc duoc, nen chi nhin mirror thi khong lo ra lenh doc sai
      foreach (model.regs[i]) begin
        model.regs[i].read(st, rv, UVM_FRONTDOOR, .parent(this));
        if (st != UVM_IS_OK) `uvm_error("RAL", $sformatf("%s read status %s", model.regs[i].get_name(), st.name()))
        if (rv[31:0] !== wv[i][31:0])
          `uvm_error("RAL", $sformatf("%s read 0x%08h, written 0x%08h", model.regs[i].get_name(), rv[31:0], wv[i][31:0]))
        n_checked++;
      end
      // mirror van phai khop voi phan cung
      foreach (model.regs[i]) model.regs[i].mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    end
  endtask
endclass

// Chay cac register sequence co san cua UVM, roi vip_ral_rw_seq
class vip_ral_suite_seq extends uvm_reg_sequence #(uvm_sequence #(uvm_reg_item));
  `uvm_object_utils(vip_ral_suite_seq)
  vip_test_reg_block model;

  function new(string name = "vip_ral_suite_seq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_reg_hw_reset_seq reset_seq = uvm_reg_hw_reset_seq::type_id::create("reset_seq");
    uvm_reg_bit_bash_seq bash_seq  = uvm_reg_bit_bash_seq::type_id::create("bash_seq");
    vip_ral_rw_seq       rw_seq    = vip_ral_rw_seq::type_id::create("rw_seq");
    reset_seq.model = model;
    reset_seq.start(null);
    bash_seq.model = model;
    bash_seq.start(null);
    rw_seq.model = model;
    rw_seq.start(null);
    `uvm_info("RAL", $sformatf("Register suite done: reset check, bit bash, %0d read-back checks", rw_seq.n_checked), UVM_NONE)
  endtask
endclass

`endif
