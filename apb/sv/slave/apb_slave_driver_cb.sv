// Hook callback cua slave APB active.

`ifndef APB_SLAVE_DRIVER_CB_SV
`define APB_SLAVE_DRIVER_CB_SV

typedef class apb_slave_driver;

class apb_slave_driver_cb extends uvm_callback;
  `uvm_object_utils(apb_slave_driver_cb)

  function new(string name = "apb_slave_driver_cb");
    super.new(name);
  endfunction

  virtual task pre_respond(apb_slave_driver driver, apb_seq_item rsp);
  endtask
endclass : apb_slave_driver_cb

`endif // APB_SLAVE_DRIVER_CB_SV
