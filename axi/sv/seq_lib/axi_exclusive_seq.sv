`ifndef AXI_EXCLUSIVE_SEQ_SV
`define AXI_EXCLUSIVE_SEQ_SV

// Sequence exclusive access cho AXI
// Doc exclusive, roi ghi exclusive gia tri + 1 (kieu read-modify-write
// nguyen tu, vi du spinlock); ca hai deu mong doi EXOKAY khi o giua khong co
// master nao khac ghi vao o nho do.
class axi_exclusive_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_exclusive_seq)

  rand bit [31:0] target_addr;
  rand bit [3:0]  excl_id;

  axi_resp_e      rd_resp, wr_resp;

  constraint c_addr { target_addr[1:0] == 0; soft target_addr inside {[32'h0000_1000:32'h0000_FFFF]}; }
  constraint c_id   { soft excl_id inside {[0:3]}; }

  function new(string name = "axi_exclusive_seq");
    super.new(name);
    target_addr = 32'h0000_1000;
  endfunction

  virtual task body();
    axi_master_read_seq  rd;
    axi_master_write_seq wr;
    `uvm_info("EXCL_SEQ", $sformatf("Starting Exclusive Access: addr=0x%08h id=%0d", target_addr, excl_id), UVM_LOW)
    `uvm_do_with(rd, { addr == target_addr; id == excl_id; len == 0; size == 2; lock == AXI_LOCK_EXCLUSIVE; delay == 0; })
    rd_resp = rd.resp.size() ? rd.resp[0] : AXI_RESP_OKAY;
    if (rd_resp != AXI_RESP_EXOKAY) `uvm_warning("EXCL_SEQ", "Exclusive Read did not return EXOKAY")
    `uvm_do_with(wr, { addr == target_addr; id == excl_id; len == 0; size == 2; lock == AXI_LOCK_EXCLUSIVE; delay == 0;
                       data[0] == rd.data[0] + 1; })
    wr_resp = wr.resp;
    `uvm_info("EXCL_SEQ", $sformatf("Exclusive write of 0x%08h: %s", rd.data[0] + 1, wr_resp.name()), UVM_LOW)
  endtask
endclass

`endif
