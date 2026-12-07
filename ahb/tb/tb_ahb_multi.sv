`timescale 1ns/1ps

// Mot VIP master va hai VIP slave sau bo giai ma dia chi (HADDR[12]).
import uvm_pkg::*;
`include "uvm_macros.svh"
import ahb_pkg::*;

`include "ahb_base_test.sv"
`include "ahb_multi_slave_test.sv"

module tb_ahb_multi;
  logic HCLK, HRESETn;
  initial begin HCLK = 0; forever #5 HCLK = ~HCLK; end
  initial begin HRESETn = 0; #20 HRESETn = 1; end

  ahb_if m_if (HCLK, HRESETn);   // phia master
  ahb_if s0_if(HCLK, HRESETn);   // phia slave 0
  ahb_if s1_if(HCLK, HRESETn);   // phia slave 1

  // HREADY lay tu bo mux, khong phai tu mot slave
  initial begin
    m_if.hready_from_slave  = 1'b0;
    s0_if.hready_from_slave = 1'b0;
    s1_if.hready_from_slave = 1'b0;
  end

  // address phase phat toi ca hai slave
  assign {s0_if.HADDR, s0_if.HTRANS, s0_if.HWRITE, s0_if.HSIZE, s0_if.HBURST, s0_if.HPROT, s0_if.HMASTLOCK, s0_if.HWDATA} =
         {m_if.HADDR,  m_if.HTRANS,  m_if.HWRITE,  m_if.HSIZE,  m_if.HBURST,  m_if.HPROT,  m_if.HMASTLOCK,  m_if.HWDATA};
  assign {s1_if.HADDR, s1_if.HTRANS, s1_if.HWRITE, s1_if.HSIZE, s1_if.HBURST, s1_if.HPROT, s1_if.HMASTLOCK, s1_if.HWDATA} =
         {m_if.HADDR,  m_if.HTRANS,  m_if.HWRITE,  m_if.HSIZE,  m_if.HBURST,  m_if.HPROT,  m_if.HMASTLOCK,  m_if.HWDATA};

  // bo giai ma
  assign s0_if.HSEL = (m_if.HADDR[12] == 1'b0);
  assign s1_if.HSEL = (m_if.HADDR[12] == 1'b1);

  // slave dang giu data phase hien tai (chot khi address phase duoc nhan)
  logic dsel;
  always_ff @(posedge HCLK or negedge HRESETn)
    if (!HRESETn)            dsel <= 1'b0;
    else if (m_if.HREADY)    dsel <= m_if.HADDR[12];

  wire hready = dsel ? s1_if.HREADYOUT : s0_if.HREADYOUT;
  assign m_if.HREADY  = hready;
  assign s0_if.HREADY = hready;
  assign s1_if.HREADY = hready;
  assign m_if.HRDATA  = dsel ? s1_if.HRDATA : s0_if.HRDATA;
  assign m_if.HRESP   = dsel ? s1_if.HRESP  : s0_if.HRESP;

  initial begin
    uvm_config_db#(virtual ahb_if)::set(null, "*", "m_vif",  m_if);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "s0_vif", s0_if);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "s1_vif", s1_if);
    uvm_config_db#(virtual ahb_if)::set(null, "*", "vif",    m_if);   // perf monitor
    run_test();
  end
endmodule
