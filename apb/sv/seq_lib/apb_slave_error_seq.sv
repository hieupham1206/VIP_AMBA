// Sequence slave tra loi bang PSLVERR.

`ifndef APB_SLAVE_ERROR_SEQ_SV
`define APB_SLAVE_ERROR_SEQ_SV

class apb_slave_error_seq extends apb_base_seq;

  `uvm_object_utils(apb_slave_error_seq)

  int unsigned min_delay  = 0;
  int unsigned max_delay  = 2;
  int unsigned num_resp   = 100;
  int unsigned error_rate = 30;  // phan tram (0-100)

  function new(string name = "apb_slave_error_seq");
    super.new(name);
  endfunction

  virtual task body();
    apb_seq_item rsp;
    int unsigned lo = this.min_delay;
    int unsigned hi = this.max_delay;

    for (int i = 0; i < num_resp; i++) begin
      rsp = apb_seq_item::type_id::create($sformatf("err_resp_%0d", i));
      begin int unsigned d = $urandom_range(lo, hi);   // item co "soft resp_delay == 0"
      start_item(rsp);
      if (!rsp.randomize() with {
        resp_delay == d;
      }) begin
        `uvm_fatal(get_type_name(), "Randomization failed")
      end
      // Gan response sau randomize theo ti le loi
      if ($urandom_range(0, 99) < error_rate)
        rsp.resp = APB_SLVERR;
      else
        rsp.resp = APB_OKAY;
      finish_item(rsp);
      end
    end
  endtask

endclass : apb_slave_error_seq

`endif
