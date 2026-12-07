`ifndef AHB_MASTER_DRIVER_CB_SV
`define AHB_MASTER_DRIVER_CB_SV

typedef class ahb_master_driver;

// Hook callback cua driver master AHB. pre_send() duoc goi khi driver lay
// item moi tu sequencer, truoc khi lai address phase cua no.
// No la task giong hook cua APB va AXI, nhung chay ben trong vong lap
// pipeline theo clock, nen khong duoc ton thoi gian mo phong.
// Cach dung thuong gap: gan item.inject de gay vi pham giao thuc, hoac sua
// cac truong cua item (busy_cycles, prot, ...) ma khong phai sua sequence.
class ahb_master_driver_cb extends uvm_callback;
  `uvm_object_utils(ahb_master_driver_cb)

  function new(string name = "ahb_master_driver_cb");
    super.new(name);
  endfunction

  virtual task pre_send(ahb_master_driver driver, ahb_seq_item item);
  endtask
endclass : ahb_master_driver_cb

`endif
