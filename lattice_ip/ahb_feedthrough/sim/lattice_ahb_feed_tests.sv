// Cac test cho ahb_feedthrough cua Lattice.

`ifndef LATTICE_AHB_FEED_TESTS_SV
`define LATTICE_AHB_FEED_TESTS_SV

class lattice_ahb_feed_base_test extends ahb_base_test;
  `uvm_component_utils(lattice_ahb_feed_base_test)
  function new(string name = "lattice_ahb_feed_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

// Ghi va doc lai hai word qua feedthrough
class lattice_ahb_feed_basic_test extends lattice_ahb_feed_base_test;
  `uvm_component_utils(lattice_ahb_feed_basic_test)
  function new(string name = "lattice_ahb_feed_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(32'h0000_0000, 32'hDEAD_BEEF);
    send_read(32'h0000_0000);
    write_reg(32'h0000_0004, 32'hCAFE_BABE);
    send_read(32'h0000_0004);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// 16 lenh ghi pipeline, roi 16 lenh doc pipeline
class lattice_ahb_feed_sequential_test extends lattice_ahb_feed_base_test;
  `uvm_component_utils(lattice_ahb_feed_sequential_test)
  function new(string name = "lattice_ahb_feed_sequential_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 16; i++) write_reg(i * 4, 32'hF000_0000 + i);
    for (int i = 0; i < 16; i++) send_read(i * 4);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

// 20 cap ghi / doc lai ngau nhien trong 256 byte dau
class lattice_ahb_feed_random_test extends lattice_ahb_feed_base_test;
  `uvm_component_utils(lattice_ahb_feed_random_test)
  function new(string name = "lattice_ahb_feed_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 20; i++) begin
      bit [31:0] a = $urandom_range(0, 63) * 4;
      write_reg(a, $urandom());
      send_read(a);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass

`endif
