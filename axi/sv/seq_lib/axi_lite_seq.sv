`ifndef AXI_LITE_SEQ_SV
`define AXI_LITE_SEQ_SV

// Cac sequence AXI4-Lite: truy cap word mot beat (len = 0, INCR, truy cap
// thuong, ID 0), item luon la AXI4-Lite bat ke giao thuc cua agent

class axi_lite_write_seq extends axi_master_write_seq;
  `uvm_object_utils(axi_lite_write_seq)

  constraint c_lite { len == 0; size == 2; burst == AXI_BURST_INCR; lock == AXI_LOCK_NORMAL;
                      soft id == 0; soft delay == 0; addr[1:0] == 0; }

  function new(string name = "axi_lite_write_seq");
    super.new(name);
    lite = 1;
  endfunction
endclass

class axi_lite_read_seq extends axi_master_read_seq;
  `uvm_object_utils(axi_lite_read_seq)

  bit [31:0] read_data;

  constraint c_lite { len == 0; size == 2; burst == AXI_BURST_INCR; lock == AXI_LOCK_NORMAL;
                      soft id == 0; soft delay == 0; addr[1:0] == 0; }

  function new(string name = "axi_lite_read_seq");
    super.new(name);
    lite = 1;
  endfunction

  virtual task body();
    super.body();
    read_data = data[0];
  endtask
endclass

// ghi num_regs thanh ghi bang gia tri ngau nhien, roi doc lai va so sanh
class axi_lite_wr_rd_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_lite_wr_rd_seq)

  rand int        num_regs;
  rand bit [31:0] base_addr;

  constraint c_default {
    soft num_regs inside {[4:16]};
    base_addr[1:0] == 0;
    soft base_addr inside {[32'h0000_0000:32'h0000_FF00]};
  }

  function new(string name = "axi_lite_wr_rd_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_lite_write_seq wr;
    axi_lite_read_seq  rd;
    bit [31:0] expected[$];
    `uvm_info("LITE_TEST", $sformatf("AXI4-Lite Write/Read test: %0d registers at base=0x%08h", num_regs, base_addr), UVM_LOW)
    for (int i = 0; i < num_regs; i++) begin
      bit [31:0] v = $urandom();
      expected.push_back(v);
      `uvm_do_with(wr, { addr == base_addr + i * 4; data[0] == v; })
    end
    for (int i = 0; i < num_regs; i++)
      `uvm_do_with(rd, { addr == base_addr + i * 4; chk_data == 1; exp_data[0] == expected[i]; })
  endtask
endclass

`endif
