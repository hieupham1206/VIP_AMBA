// Ghi vao dia chi khong can (checker bat khi o strict mode).

`ifndef APB_MASTER_ERROR_SEQ_SV
`define APB_MASTER_ERROR_SEQ_SV

class apb_master_error_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_error_seq)

  rand int unsigned num_errors;

  constraint c_defaults {
    soft num_errors inside {[2:6]};
  }

  function new(string name = "apb_master_error_seq");
    super.new(name);
    num_errors = 3;
  endfunction

  virtual task body();
    for (int i = 0; i < num_errors; i++) begin
      req = new_item($sformatf("error_%0d", i));
      start_item(req);
      req.c_addr_align.constraint_mode(0);   // cho phep dia chi khong can
      if (!req.randomize() with { direction == APB_WRITE; addr[1:0] != 2'b00; })
        `uvm_fatal(get_type_name(), "Randomization failed")
      finish_item(req);
    end
    `uvm_info(get_type_name(), $sformatf("Error injection: %0d error transactions", num_errors), UVM_MEDIUM)
  endtask

endclass : apb_master_error_seq

`endif
