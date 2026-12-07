`ifndef AXI_UNALIGNED_NARROW_SEQ_SV
`define AXI_UNALIGNED_NARROW_SEQ_SV

// Cac tinh nang burst AXI4 duoc ghi va doc lai (scoreboard kiem tra):
//   burst FIXED, burst WRAP vuot bien quay vong, INCR narrow (beat 16 bit
//   tren lane xoay vong), INCR bat dau khong can, va mot lenh doc ca do rong
//   tren vung narrow / khong can (kieu truy cap khac se lo ra loi lane va loi
//   tang dia chi ma doc lai cung kieu se che mat)
class axi_unaligned_narrow_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_unaligned_narrow_seq)

  function new(string name = "axi_unaligned_narrow_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;

    // 1. FIXED, 4 beat moi beat 4 byte
    `uvm_do_with(wr, { addr == 32'h1000; id == 1; len == 3; size == 2; burst == AXI_BURST_FIXED; delay == 0;
                       data[0] == 32'h1111_1111; data[1] == 32'h2222_2222; data[2] == 32'h3333_3333; data[3] == 32'h4444_4444; })
    `uvm_do_with(rd, { addr == 32'h1000; id == 1; len == 3; size == 2; burst == AXI_BURST_FIXED; delay == 0; })

    // 2. WRAP4 o 0x1014 (bien 0x1010-0x101F)
    `uvm_do_with(wr, { addr == 32'h1014; id == 2; len == 3; size == 2; burst == AXI_BURST_WRAP; delay == 0;
                       data[0] == 32'hAAAA_0001; data[1] == 32'hAAAA_0002; data[2] == 32'hAAAA_0003; data[3] == 32'hAAAA_0004; })
    `uvm_do_with(rd, { addr == 32'h1014; id == 2; len == 3; size == 2; burst == AXI_BURST_WRAP; delay == 0; })

    // 3. INCR narrow: beat 16 bit tren lane xen ke (WSTRB 0011, 1100, ...)
    `uvm_do_with(wr, { addr == 32'h1020; id == 3; len == 3; size == 1; delay == 0;
                       data[0] == 32'h0000_BEEF; data[1] == 32'hCAFE_0000; data[2] == 32'h0000_FACE; data[3] == 32'hFEED_0000; })
    `uvm_do_with(rd, { addr == 32'h1020; id == 3; len == 3; size == 1; delay == 0; })

    // 4. INCR bat dau khong can o 0x1031 (beat 0: lane 1-3, beat 1: tat ca lane)
    `uvm_do_with(wr, { addr == 32'h1031; id == 4; len == 1; size == 2; delay == 0;
                       data[0] == 32'hDDCC_BB00; data[1] == 32'h8877_6655; })
    `uvm_do_with(rd, { addr == 32'h1031; id == 4; len == 1; size == 2; delay == 0; })

    // 5. doc ca do rong 0x1020-0x103F de doi chieu
    `uvm_do_with(rd, { addr == 32'h1020; id == 5; len == 7; size == 2; delay == 0; })
  endtask

endclass : axi_unaligned_narrow_seq

`endif
