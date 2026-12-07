// Cac test cho bo doi do rong AXI cua Vivado (32 sang 64 bit).
`ifndef VIVADO_DWIDTH_TESTS_SV
`define VIVADO_DWIDTH_TESTS_SV
class vivado_dwidth_narrow_test extends vivado_axi_base_test;
  `uvm_component_utils(vivado_dwidth_narrow_test)
  function new(string name = "vivado_dwidth_narrow_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task body();
    axi_master_write_read_seq seq;
    for (int sz = 0; sz < 3; sz++)
      for (int off = 0; off < 8; off += (1 << sz)) begin
        seq = axi_master_write_read_seq::type_id::create("narrow");
        if (!seq.randomize() with { addr == 32'h400 + sz * 'h100 + off; size == sz; len == 7; burst == AXI_BURST_INCR; })
          `uvm_fatal(get_type_name(), "randomization failed")
        seq.start(master_sqr());
      end
    for (int k = 0; k < 2; k++) begin
      seq = axi_master_write_read_seq::type_id::create("wrap");
      if (!seq.randomize() with { addr == 32'h0804 + k * 'h100; size == 2; len == (k ? 7 : 3); burst == AXI_BURST_WRAP; })
        `uvm_fatal(get_type_name(), "randomization failed")
      seq.start(master_sqr());
    end
  endtask
endclass
`endif
