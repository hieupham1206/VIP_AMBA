`ifndef AXI_WRAP_SEQ_SV
`define AXI_WRAP_SEQ_SV

// Burst WRAP (2, 4, 8 hoac 16 beat, beat 1-4 byte) ghi du lieu ngau nhien,
// roi doc lai (scoreboard kiem tra)
class axi_wrap_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_wrap_seq)

  rand bit [31:0] target_addr;
  rand bit [2:0]  burst_size;
  rand bit [7:0]  burst_len;

  constraint c_wrap_len  { burst_len inside {8'h01, 8'h03, 8'h07, 8'h0f}; }
  constraint c_wrap_size { burst_size inside {0, 1, 2}; }
  constraint c_wrap_addr { target_addr % (1 << burst_size) == 0;
                           soft target_addr inside {[32'h0000_2000:32'h0000_2FFF]}; }

  function new(string name = "axi_wrap_seq");
    super.new(name);
    target_addr = 32'h0000_2000;  burst_size = 2;  burst_len = 3;
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    `uvm_info("WRAP_SEQ", $sformatf("WRAP burst: addr=0x%08h len=%0d size=%0d", target_addr, burst_len, burst_size), UVM_LOW)
    `uvm_do_with(wr, { addr == target_addr; id == 4'hC; len == burst_len; size == burst_size; burst == AXI_BURST_WRAP; delay == 0; })
    `uvm_do_with(rd, { addr == target_addr; id == 4'hC; len == burst_len; size == burst_size; burst == AXI_BURST_WRAP; delay == 0; })
  endtask
endclass
`endif
