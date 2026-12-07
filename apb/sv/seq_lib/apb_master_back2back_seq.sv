// Transfer toi cac word lien tiep, khong co chu ky idle o giua.

`ifndef APB_MASTER_BACK2BACK_SEQ_SV
`define APB_MASTER_BACK2BACK_SEQ_SV

class apb_master_back2back_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_back2back_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] start_addr;
  rand int unsigned                 num_trans;

  constraint c_defaults {
    soft num_trans inside {[4:10]};
    soft start_addr == 0;
  }

  function new(string name = "apb_master_back2back_seq");
    super.new(name);
    num_trans = 8;
  endfunction

  virtual task body();
    int unsigned step = data_width() / 8;
    for (int i = 0; i < num_trans; i++) begin
      req = new_item($sformatf("b2b_%0d", i));
      start_item(req);
      if (!req.randomize() with { addr == local::start_addr + i * step; delay == 0; })
        `uvm_fatal(get_type_name(), $sformatf("Randomization failed at index %0d", i))
      finish_item(req);
    end
    `uvm_info(get_type_name(), $sformatf("Back2back: %0d transfers from 0x%08h",
              num_trans, start_addr), UVM_MEDIUM)
  endtask

endclass : apb_master_back2back_seq

`endif
