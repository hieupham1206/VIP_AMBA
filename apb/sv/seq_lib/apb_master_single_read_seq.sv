// Mot lenh doc APB.

`ifndef APB_MASTER_SINGLE_READ_SEQ_SV
`define APB_MASTER_SINGLE_READ_SEQ_SV

class apb_master_single_read_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_single_read_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [2:0]                    prot;
  rand int unsigned                 delay;
  rand bit [APB_MAX_DATA_WIDTH-1:0] exp_data;
  rand bit [APB_MAX_DATA_WIDTH-1:0] exp_mask;
  rand bit                          chk_resp;
  rand apb_resp_e                   exp_resp;

  logic [APB_MAX_DATA_WIDTH-1:0]    rdata;
  apb_resp_e                        resp;

  constraint c_defaults {
    soft delay inside {[0:3]};
    soft exp_mask == 0;
    soft chk_resp == 0;
    soft exp_resp == APB_OKAY;
  }

  function new(string name = "apb_master_single_read_seq");
    super.new(name);
  endfunction

  virtual task body();
    req = new_item("read_item");
    start_item(req);
    if (!req.randomize() with {
          direction == APB_READ;
          addr      == local::addr;
          prot      == local::prot;
          delay     == local::delay;
        })
      `uvm_fatal(get_type_name(), "Randomization failed")
    finish_item(req);
    rdata = req.rdata;
    resp  = req.resp;
    // So sanh 4 trang thai: bit duoc kiem tra ma la X thi tinh la sai
    if (exp_mask != 0 && (rdata & exp_mask) !== (exp_data & exp_mask))
      `uvm_error(get_type_name(), $sformatf("Read 0x%08h: data 0x%08h, expected 0x%08h (mask 0x%08h)",
                 addr, rdata, exp_data, exp_mask))
    if (chk_resp && resp != exp_resp)
      `uvm_error(get_type_name(), $sformatf("Read 0x%08h: response %s, expected %s",
                 addr, resp.name(), exp_resp.name()))
    `uvm_info(get_type_name(), $sformatf("Read: addr=0x%08h rdata=0x%08h resp=%s",
              req.addr, rdata, resp.name()), UVM_MEDIUM)
  endtask

endclass : apb_master_single_read_seq

`endif
