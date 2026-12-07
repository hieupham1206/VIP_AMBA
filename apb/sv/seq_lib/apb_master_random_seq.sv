// Transfer ngau nhien trong mot vung dia chi.

`ifndef APB_MASTER_RANDOM_SEQ_SV
`define APB_MASTER_RANDOM_SEQ_SV

class apb_master_random_seq extends apb_base_seq;

  `uvm_object_utils(apb_master_random_seq)

  rand int unsigned                 num_trans;
  rand bit [APB_MAX_ADDR_WIDTH-1:0] addr_lo;
  rand bit [APB_MAX_ADDR_WIDTH-1:0] addr_hi;
  rand int unsigned                 wr_pct;
  rand int unsigned                 max_delay;
  int unsigned                      part  = 0;
  int unsigned                      parts = 1;

  constraint c_defaults {
    soft num_trans inside {[5:20]};
    soft addr_lo == 0;
    soft addr_hi == 32'h0000_0FFF;
    addr_lo <= addr_hi;
    soft wr_pct == 50;
    wr_pct <= 100;
    soft max_delay == 15;
    max_delay <= 15;
  }

  function new(string name = "apb_master_random_seq");
    super.new(name);
    num_trans = 10;
    addr_hi   = 32'h0000_0FFF;
    wr_pct    = 50;
    max_delay = 15;
  endfunction

  virtual task body();
    for (int i = 0; i < num_trans; i++) begin
      req = new_item($sformatf("rand_%0d", i));
      start_item(req);
      if (!req.randomize() with {
            addr inside {[local::addr_lo:local::addr_hi]};
            direction dist {APB_WRITE := local::wr_pct, APB_READ := 100 - local::wr_pct};
            delay <= local::max_delay;
            ((addr >> 6) % local::parts) == local::part;
          })
        `uvm_fatal(get_type_name(), $sformatf("Randomization failed at index %0d", i))
      finish_item(req);
    end
    `uvm_info(get_type_name(), $sformatf("Random: %0d transactions in [0x%08h:0x%08h]",
              num_trans, addr_lo, addr_hi), UVM_MEDIUM)
  endtask

endclass : apb_master_random_seq

`endif
