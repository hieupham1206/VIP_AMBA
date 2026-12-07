// Hook callback cua slave AXI active.

`ifndef AXI_SLAVE_DRIVER_CB_SV
`define AXI_SLAVE_DRIVER_CB_SV

typedef class axi_slave_driver;

class axi_slave_driver_cb extends uvm_callback;
  `uvm_object_utils(axi_slave_driver_cb)

  function new(string name = "axi_slave_driver_cb");
    super.new(name);
  endfunction

  virtual task pre_respond(axi_slave_driver driver, axi_seq_item rsp);
  endtask
endclass : axi_slave_driver_cb

`endif // AXI_SLAVE_DRIVER_CB_SV
