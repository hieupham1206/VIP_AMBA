`ifndef AHB_SLAVE_SEQ_LIB_SV
`define AHB_SLAVE_SEQ_LIB_SV

// Cac sequence slave cua VIP AHB (cung cac knob voi apb_slave_response_seq va
// apb_slave_error_seq). Slave active xin mot item cho moi transfer
// (try_next_item); resp va resp_delay cua item quyet dinh cach tra loi. Khi
// sequence ket thuc, slave lai tra loi theo cau hinh cua no.

// Tra OKAY sau resp_delay trong [min_delay:max_delay] chu ky
class ahb_slave_response_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_slave_response_seq)

  int unsigned min_delay = 0;
  int unsigned max_delay = 2;
  int unsigned num_resp  = 100;

  function new(string name = "ahb_slave_response_seq");
    super.new(name);
  endfunction

  virtual task body();
    for (int i = 0; i < num_resp; i++) begin
      ahb_seq_item rsp = ahb_seq_item::type_id::create($sformatf("resp_%0d", i));
      begin int unsigned d = $urandom_range(min_delay, max_delay);   // item co "soft resp_delay == 0"
      start_item(rsp);
      if (!rsp.randomize() with { resp_delay == d; })
        `uvm_fatal(get_type_name(), "Randomization failed")
      rsp.resp = AHB_OKAY;
      finish_item(rsp);
      end
    end
  endtask
endclass : ahb_slave_response_seq

// error_rate phan tram so transfer duoc tra ERROR hai chu ky
class ahb_slave_error_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_slave_error_seq)

  int unsigned min_delay  = 0;
  int unsigned max_delay  = 2;
  int unsigned num_resp   = 100;
  int unsigned error_rate = 30;  // phan tram (0-100)

  function new(string name = "ahb_slave_error_seq");
    super.new(name);
  endfunction

  virtual task body();
    for (int i = 0; i < num_resp; i++) begin
      ahb_seq_item rsp = ahb_seq_item::type_id::create($sformatf("err_resp_%0d", i));
      begin int unsigned d = $urandom_range(min_delay, max_delay);   // item co "soft resp_delay == 0"
      start_item(rsp);
      if (!rsp.randomize() with { resp_delay == d; })
        `uvm_fatal(get_type_name(), "Randomization failed")
      if ($urandom_range(0, 99) < error_rate) rsp.resp = AHB_ERROR;
      else rsp.resp = AHB_OKAY;
      finish_item(rsp);
      end
    end
  endtask
endclass : ahb_slave_error_seq

`endif // AHB_SLAVE_SEQ_LIB_SV
