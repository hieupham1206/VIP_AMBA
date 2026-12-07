// Mot lenh ghi APB.

`ifndef APB_MASTER_SINGLE_WRITE_SEQ_SV
`define APB_MASTER_SINGLE_WRITE_SEQ_SV

class apb_master_single_write_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_single_write_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [APB_MAX_DATA_WIDTH-1:0] data;
  rand bit [APB_MAX_STRB_WIDTH-1:0] strb;
  rand bit [2:0]                    prot;
  rand int unsigned                 delay;
  rand bit                          chk_resp;
  rand apb_resp_e                   exp_resp;

  apb_resp_e                        resp;

  constraint c_defaults {
    soft strb == {APB_MAX_STRB_WIDTH{1'b1}};
    soft delay inside {[0:3]};
    soft chk_resp == 0;
    soft exp_resp == APB_OKAY;
  }

  function new(string name = "apb_master_single_write_seq");
    super.new(name);
    strb = '1;
  endfunction

  virtual task body();
    bit [APB_MAX_STRB_WIDTH-1:0] lanes = full_strb();
    req = new_item("write_item");
    start_item(req);
    if (!req.randomize() with {
          direction == APB_WRITE;
          addr      == local::addr;
          data      == local::data;
          strb      == (local::strb & lanes);
          prot      == local::prot;
          delay     == local::delay;
        })
      `uvm_fatal(get_type_name(), "Randomization failed")
    finish_item(req);
    resp = req.resp;
    if (chk_resp && resp != exp_resp)
      `uvm_error(get_type_name(), $sformatf("Write 0x%08h: response %s, expected %s",
                 addr, resp.name(), exp_resp.name()))
    `uvm_info(get_type_name(), $sformatf("Write: addr=0x%08h data=0x%08h strb=0x%01h resp=%s",
              req.addr, req.data, req.strb, resp.name()), UVM_MEDIUM)
  endtask

endclass : apb_master_single_write_seq

`endif
