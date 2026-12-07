`ifndef AHB_REG_ADAPTER_SV
`define AHB_REG_ADAPTER_SV

// Adapter cho register layer UVM, dung voi agent master AHB.
// Driver AHB pipeline nha item ngay khi address phase duoc nhan, truoc khi
// data phase ket thuc; no tra du lieu doc va HRESP qua mot response item
// (put_response) cho item co bat want_response, adapter nay dung cach do.
// bus2reg cung chuyen cac item cua monitor ma uvm_reg_predictor nhan duoc:
// HWDATA / HRDATA cua chung chua ca bus, nen ca hai deu lay theo byte lane cua dia chi.
class ahb_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(ahb_reg_adapter)

  int unsigned data_bytes = 4;   // do rong bus tinh bang byte: thanh ghi 32 bit nam o lane addr % data_bytes

  function new(string name = "ahb_reg_adapter");
    super.new(name);
    supports_byte_enable = 0;   // AHB chon byte bang HSIZE/HADDR: truy cap ca word
    provides_responses   = 1;
  endfunction

  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    ahb_seq_item item = ahb_seq_item::type_id::create("ahb_reg_item");
    item.addr          = rw.addr;
    item.trans         = AHB_NONSEQ;
    item.direction         = (rw.kind == UVM_WRITE) ? AHB_WRITE : AHB_READ;
    item.size          = ahb_size_e'($clog2(rw.n_bits / 8));
    item.burst         = AHB_SINGLE;
    item.prot          = 4'b0011;     // data, privileged (mac dinh cua IHI 0033 khi khong biet)
    item.wdata         = rw.data;
    item.busy_cycles   = 0;
    item.want_response = 1;
    return item;
  endfunction

  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    ahb_seq_item item;
    if (!$cast(item, bus_item)) begin
      `uvm_fatal(get_type_name(), "bus2reg: not an ahb_seq_item")
      return;
    end
    rw.kind   = (item.direction == AHB_WRITE) ? UVM_WRITE : UVM_READ;
    rw.addr   = item.addr;
    rw.data   = ((item.direction == AHB_WRITE) ? item.wdata : item.rdata) >> (8 * (item.addr % data_bytes));
    rw.status = (item.resp == AHB_ERROR) ? UVM_NOT_OK : UVM_IS_OK;
  endfunction
endclass : ahb_reg_adapter

`endif
