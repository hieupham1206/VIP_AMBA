// Doc cac word lien tiep.

`ifndef APB_MASTER_BURST_READ_SEQ_SV
`define APB_MASTER_BURST_READ_SEQ_SV

class apb_master_burst_read_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_burst_read_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] start_addr;
  rand int unsigned                 burst_len;
  rand int unsigned                 addr_incr;
  rand int unsigned                 delay;

  logic [APB_MAX_DATA_WIDTH-1:0]    read_data[$];
  apb_resp_e                        resp[$];

  constraint c_defaults {
    soft burst_len inside {[2:8]};
    burst_len inside {[1:1024]};
    soft addr_incr == 0;
    soft delay inside {[0:2]};
  }

  function new(string name = "apb_master_burst_read_seq");
    super.new(name);
    burst_len = 4;
  endfunction

  virtual task body();
    int unsigned step = (addr_incr != 0) ? addr_incr : data_width() / 8;
    read_data.delete();
    resp.delete();
    for (int i = 0; i < burst_len; i++) begin
      apb_master_single_read_seq rd;
      `uvm_do_with(rd, { addr == local::start_addr + i * step; delay == local::delay; })
      read_data.push_back(rd.rdata);
      resp.push_back(rd.resp);
    end
    `uvm_info(get_type_name(), $sformatf("Burst read: %0d transfers from 0x%08h",
              burst_len, start_addr), UVM_MEDIUM)
  endtask

endclass : apb_master_burst_read_seq

`endif
