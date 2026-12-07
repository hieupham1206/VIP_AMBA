// Hook callback cua slave AHB active.

`ifndef AHB_SLAVE_DRIVER_CB_SV
`define AHB_SLAVE_DRIVER_CB_SV

typedef class ahb_slave_driver;

class ahb_slave_driver_cb extends uvm_callback;
  `uvm_object_utils(ahb_slave_driver_cb)

  function new(string name = "ahb_slave_driver_cb");
    super.new(name);
  endfunction

  virtual task pre_respond(ahb_slave_driver driver, ahb_seq_item rsp);
  endtask
endclass : ahb_slave_driver_cb

`endif // AHB_SLAVE_DRIVER_CB_SV
