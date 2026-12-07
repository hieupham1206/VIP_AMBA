// Ghi cac word lien tiep.

`ifndef APB_MASTER_BURST_WRITE_SEQ_SV
`define APB_MASTER_BURST_WRITE_SEQ_SV

class apb_master_burst_write_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_burst_write_seq)

  rand bit [APB_MAX_ADDR_WIDTH-1:0] start_addr;
  rand int unsigned                 burst_len;
  rand int unsigned                 addr_incr;
  rand bit [APB_MAX_DATA_WIDTH-1:0] data_pattern;
  rand bit                          incr_data;
  rand bit                          random_data;
  rand bit                          random_strb;
  rand int unsigned                 delay;

  constraint c_defaults {
    soft burst_len inside {[2:8]};
    burst_len inside {[1:1024]};
    soft addr_incr == 0;
    soft data_pattern == 32'hA5A5_0000;
    soft incr_data == 1;
    soft random_data == 0;
    soft random_strb == 0;
    soft delay inside {[0:2]};
  }

  function new(string name = "apb_master_burst_write_seq");
    super.new(name);
    burst_len    = 4;
    data_pattern = 32'hA5A5_0000;
    incr_data    = 1;
  endfunction

  virtual task body();
    int unsigned step = (addr_incr != 0) ? addr_incr : data_width() / 8;
    for (int i = 0; i < burst_len; i++) begin
      apb_master_single_write_seq wr;
      bit [APB_MAX_DATA_WIDTH-1:0] d = incr_data ? (data_pattern + i) : data_pattern;
      bit [APB_MAX_STRB_WIDTH-1:0] s = random_strb ? $urandom() : '1;
      `uvm_do_with(wr, {
        addr  == local::start_addr + i * step;
        delay == local::delay;
        strb  == s;
        !local::random_data -> data == d;
      })
    end
    `uvm_info(get_type_name(), $sformatf("Burst write: %0d transfers from 0x%08h",
              burst_len, start_addr), UVM_MEDIUM)
  endtask

endclass : apb_master_burst_write_seq

`endif
