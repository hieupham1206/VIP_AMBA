`ifndef AXI_MASTER_DRIVER_CB_SV
`define AXI_MASTER_DRIVER_CB_SV

// Khai bao truoc class driver
typedef class axi_master_driver;

class axi_master_driver_cb extends uvm_callback;
  `uvm_object_utils(axi_master_driver_cb)

  function new(string name = "axi_master_driver_cb");
    super.new(name);
  endfunction

  // Task nay duoc goi ngay truoc khi driver day item transaction
  // vao cac mailbox thuc thi (AW, W, B, ...).
  // Co the override task nay de sua thuoc tinh cua item, vi du gan
  // inject = AXI_INJ_WLAST_EARLY de tiem loi WLAST luc chay ma khong phai sua sequence.
  virtual task pre_send(axi_master_driver driver, axi_seq_item item);
      // Mac dinh: khong lam gi
  endtask

endclass : axi_master_driver_cb

`endif
