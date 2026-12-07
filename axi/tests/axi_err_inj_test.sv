`ifndef AXI_ERR_INJ_TEST_SV
`define AXI_ERR_INJ_TEST_SV

// Class callback, long ben trong hoac dung rieng
class my_err_cb extends axi_master_driver_cb;
  `uvm_object_utils(my_err_cb)
  
  int pkt_count;

  function new(string name="my_err_cb");
    super.new(name);
    pkt_count = 0;
  endfunction

  virtual task pre_send(axi_master_driver driver, axi_seq_item item);
    if (item.direction == AXI_WRITE) begin
      pkt_count++;
      // Tiem loi vao goi ghi thu 3
      if (pkt_count == 3) begin
        `uvm_info("ERR_INJ_CB", "Injecting WLAST EARLY error on 3rd transaction!", UVM_LOW)
        item.inject = AXI_INJ_WLAST_EARLY;
      end
    end
  endtask
endclass

class axi_err_inj_test extends axi_base_test;
  `uvm_component_utils(axi_err_inj_test)

  my_err_cb err_injector;

  function new(string name="axi_err_inj_test", uvm_component parent=null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    // Protocol checker phai bat duoc WLAST som da tiem vao
    uvm_config_db#(string)::set(null, "*", "vip_expect", "WLAST_POSITION");
    super.build_phase(phase);
    err_injector = my_err_cb::type_id::create("err_injector");
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    // Dang ky callback vao driver cua agent master 0
    uvm_callbacks#(axi_master_driver, axi_master_driver_cb)::add(
      env.master_agt[0].driver, err_injector);
  endfunction

  task run_phase(uvm_phase phase);
    axi_master_write_seq m_seq;
    
    phase.raise_objection(this);

    // Khoi tao bo nho
    `uvm_info("ERR_INJ_TEST", "Initializing RAM with some writes...", UVM_LOW)
    m_seq = axi_master_write_seq::type_id::create("m_seq");
    
    // Ba lenh ghi 2-16 beat; lenh thu 3 (cuoi) bi callback cho WLAST som.
    // No phai la lenh ghi cuoi: sau vi pham WLAST, slave va checker khong
    // con thong nhat so beat, nen burst nao sau do cung chi sinh them
    // loi day chuyen.
    for (int i = 0; i < 3; i++) begin
      if (!m_seq.randomize() with { len inside {[1:15]}; size inside {0, 1, 2}; addr inside {[32'h0:32'h1000]}; }) begin
        `uvm_error("ERR_INJ_TEST", "Randomization failed")
      end
      m_seq.start(env.vsqr.master_sqr[0]);
    end
    
    #500ns;
    phase.drop_objection(this);
  endtask

endclass

`endif
