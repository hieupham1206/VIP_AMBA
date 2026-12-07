// Register adapter cho agent master APB.

`ifndef APB_REG_ADAPTER_SV
`define APB_REG_ADAPTER_SV

class apb_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(apb_reg_adapter)

  int unsigned data_bytes = 4;   // do rong bus tinh bang byte (so lane PSTRB)

  function new(string name = "apb_reg_adapter");
    super.new(name);
    supports_byte_enable = 1;
    provides_responses   = 0;
  endfunction

  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    apb_seq_item item = apb_seq_item::type_id::create("apb_reg_item");
    item.direction   = (rw.kind == UVM_WRITE) ? APB_WRITE : APB_READ;
    item.addr        = rw.addr;
    item.data        = rw.data;
    item.strb        = '0;
    if (rw.kind == UVM_WRITE)
      for (int i = 0; i < data_bytes; i++) item.strb[i] = (rw.byte_en[i] !== 1'b0);
    item.prot        = '0;
    item.delay = 0;
    item.data_width  = data_bytes * 8;
    return item;
  endfunction

  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    apb_seq_item item;
    if (!$cast(item, bus_item)) begin
      `uvm_fatal(get_type_name(), "bus2reg: not an apb_seq_item")
      return;
    end
    rw.kind   = (item.direction == APB_WRITE) ? UVM_WRITE : UVM_READ;
    rw.addr   = item.addr;
    rw.data   = (item.direction == APB_WRITE) ? item.data : item.rdata;
    rw.status = (item.resp == APB_SLVERR) ? UVM_NOT_OK : UVM_IS_OK;
  endfunction
endclass : apb_reg_adapter

`endif // APB_REG_ADAPTER_SV
