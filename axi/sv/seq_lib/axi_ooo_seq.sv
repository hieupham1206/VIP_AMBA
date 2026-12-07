`ifndef AXI_OOO_SEQ_SV
`define AXI_OOO_SEQ_SV

// Ba lenh ghi chay song song: driver pipeline lenh AW
// va du lieu W doc lap nhau (transaction outstanding)
class axi_master_ooo_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_master_ooo_seq)

  function new(string name = "axi_master_ooo_seq");
    super.new(name);
  endfunction

  task body();
    axi_master_write_seq w1, w2, w3;
    `uvm_info("OOO_SEQ", "Starting Out-Of-Order Master Sequence (Pipelined)", UVM_NONE)
    fork
      `uvm_do_with(w1, { addr == 32'h1000; len == 1; size == 2; data[0] == 32'hAAAA_1111; data[1] == 32'hAAAA_2222; })
      `uvm_do_with(w2, { addr == 32'h2000; len == 2; size == 2;
                         data[0] == 32'hBBBB_1111; data[1] == 32'hBBBB_2222; data[2] == 32'hBBBB_3333; })
      `uvm_do_with(w3, { addr == 32'h3000; len == 0; size == 2; data[0] == 32'hCCCC_1111; })
    join
    `uvm_info("OOO_SEQ", "Out-Of-Order Master Sequence Completed", UVM_NONE)
  endtask
endclass : axi_master_ooo_seq

`endif
