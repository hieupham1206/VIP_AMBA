// Hook callback cua driver master APB.

`ifndef APB_MASTER_DRIVER_CB_SV
`define APB_MASTER_DRIVER_CB_SV

typedef class apb_master_driver;

class apb_master_driver_cb extends uvm_callback;
  `uvm_object_utils(apb_master_driver_cb)

  function new(string name = "apb_master_driver_cb");
    super.new(name);
  endfunction

  virtual task pre_send(apb_master_driver driver, apb_seq_item item);
  endtask
endclass : apb_master_driver_cb

`endif // APB_MASTER_DRIVER_CB_SV
