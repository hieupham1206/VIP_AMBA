// Ghi moi word trong mot vung dia chi, roi doc lai tung word.

`ifndef APB_MASTER_ADDR_SWEEP_SEQ_SV
`define APB_MASTER_ADDR_SWEEP_SEQ_SV

class apb_master_addr_sweep_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_addr_sweep_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] start_addr;
  rand bit [APB_MAX_ADDR_WIDTH-1:0] end_addr;
  rand int unsigned                 addr_incr;   // 0: bang do rong bus tinh theo byte
  rand bit                          check;

  constraint c_defaults {
    soft start_addr == 0;
    soft end_addr   == 32'h0000_00FF;
    start_addr <= end_addr;
    soft addr_incr == 0;
    soft check == 0;
  }

  function new(string name = "apb_master_addr_sweep_seq");
    super.new(name);
    end_addr = 32'h0000_00FF;
  endfunction

  function bit [APB_MAX_DATA_WIDTH-1:0] pattern(bit [APB_MAX_ADDR_WIDTH-1:0] a);
    return 32'h5EE0_0000 + (a >> 2);
  endfunction

  virtual task body();
    apb_master_single_write_seq wr;
    apb_master_single_read_seq  rd;
    int unsigned step = (addr_incr != 0) ? addr_incr : data_width() / 8;
    int unsigned n = 0;

    `uvm_info(get_type_name(), "Phase 1: Write sweep", UVM_MEDIUM)
    for (longint unsigned a = start_addr; a <= end_addr; a += step) begin
      `uvm_do_with(wr, { addr == a; data == local::pattern(a); delay == 0; })
      n++;
    end

    `uvm_info(get_type_name(), "Phase 2: Read-back sweep", UVM_MEDIUM)
    for (longint unsigned a = start_addr; a <= end_addr; a += step) begin
      `uvm_do_with(rd, { addr == a; delay == 0;
                         exp_data == local::pattern(a);
                         exp_mask == (local::check ? {APB_MAX_DATA_WIDTH{1'b1}} : 0); })
      n++;
    end

    `uvm_info(get_type_name(), $sformatf("Addr sweep: %0d transfers [0x%08h:0x%08h]",
              n, start_addr, end_addr), UVM_MEDIUM)
  endtask

endclass : apb_master_addr_sweep_seq

`endif
