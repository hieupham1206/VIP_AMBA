`ifndef AXI_REG_ADAPTER_SV
`define AXI_REG_ADAPTER_SV

// Adapter cho register layer UVM, dung voi agent master AXI: moi truy cap thanh ghi
// la mot transaction mot beat (kieu AXI4-Lite: LEN = 0, SIZE = do rong bus, INCR).
// Driver AXI tra response item o B / RLAST, adapter nay dung item do.
class axi_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(axi_reg_adapter)

  int unsigned   data_bytes = 4;          // do rong bus tinh bang byte
  axi_protocol_e protocol   = AXI4_LITE;  // truong protocol cua cac item duoc tao

  // byte lane dau tien cua truy cap tai dia chi nay
  function int unsigned lane(uvm_reg_addr_t a);
    return a % data_bytes;
  endfunction

  function new(string name = "axi_reg_adapter");
    super.new(name);
    supports_byte_enable = 1;
    provides_responses   = 1;
  endfunction

  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    axi_seq_item item = axi_seq_item::type_id::create("axi_reg_item");
    item.protocol   = protocol;
    item.direction = (rw.kind == UVM_WRITE) ? AXI_WRITE : AXI_READ;
    item.addr       = rw.addr;
    item.id         = 0;
    item.len        = 0;
    item.size       = $clog2(rw.n_bits / 8);        // kich thuoc thanh ghi (narrow tren bus rong hon)
    item.burst      = AXI_BURST_INCR;
    item.lock       = AXI_LOCK_NORMAL;
    item.delay      = 0;
    item.data.delete();
    item.strb.delete();
    item.data_width = data_bytes * 8;
    item.data.push_back(rw.data << (8 * lane(rw.addr)));
    item.strb.push_back('0);
    if (rw.kind == UVM_WRITE)
      for (int i = 0; i < rw.n_bits / 8; i++) item.strb[0][lane(rw.addr) + i] = (rw.byte_en[i] !== 1'b0);
    return item;
  endfunction

  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    axi_seq_item item;
    if (!$cast(item, bus_item)) begin
      `uvm_fatal(get_type_name(), "bus2reg: not an axi_seq_item")
      return;
    end
    rw.kind   = (item.direction == AXI_WRITE) ? UVM_WRITE : UVM_READ;
    rw.addr   = item.addr;
    rw.data   = (item.data.size() > 0) ? (item.data[0] >> (8 * lane(item.addr))) : '0;
    rw.status = (item.aborted || (item.resp.size() > 0 && item.resp[0] inside {AXI_RESP_SLVERR, AXI_RESP_DECERR})) ? UVM_NOT_OK : UVM_IS_OK;
  endfunction
endclass : axi_reg_adapter

`endif
