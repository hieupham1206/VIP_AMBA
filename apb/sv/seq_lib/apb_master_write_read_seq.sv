// Ghi, doc lai va so cac byte lane da ghi.

`ifndef APB_MASTER_WRITE_READ_SEQ_SV
`define APB_MASTER_WRITE_READ_SEQ_SV

class apb_master_write_read_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_write_read_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [APB_MAX_DATA_WIDTH-1:0] data;
  rand bit [APB_MAX_STRB_WIDTH-1:0] strb;
  rand bit                          check;

  bit                               data_match;
  logic [APB_MAX_DATA_WIDTH-1:0]    rdata;

  constraint c_defaults {
    soft strb  == {APB_MAX_STRB_WIDTH{1'b1}};
    soft check == 1;
  }

  function new(string name = "apb_master_write_read_seq");
    super.new(name);
    strb  = '1;
    check = 1;
  endfunction

  virtual task body();
    apb_master_single_write_seq wr;
    apb_master_single_read_seq  rd;
    bit [APB_MAX_DATA_WIDTH-1:0] mask;

    `uvm_do_with(wr, { addr == local::addr; data == local::data; strb == local::strb; })
    `uvm_do_with(rd, { addr == local::addr; })
    rdata = rd.rdata;

    // chi so cac byte lane da ghi
    for (int i = 0; i < APB_MAX_STRB_WIDTH; i++)
      if (wr.req.strb[i]) mask[i*8 +: 8] = 8'hFF;
    data_match = ((rdata & mask) === (data & mask));   // 4 trang thai: X trong PRDATA tinh la sai
    if (!check) return;
    if (data_match)
      `uvm_info(get_type_name(), $sformatf("PASS: addr=0x%08h write=0x%08h read=0x%08h",
                addr, data, rdata), UVM_MEDIUM)
    else
      `uvm_error(get_type_name(), $sformatf("FAIL: addr=0x%08h write=0x%08h read=0x%08h (lanes 0x%0h)",
                 addr, data, rdata, wr.req.strb))
  endtask

endclass : apb_master_write_read_seq

`endif // APB_MASTER_WRITE_READ_SEQ_SV
