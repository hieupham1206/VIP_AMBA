// Package cho he AMBA: environment dung tu cac port va address map cua mot he.

`ifndef AMBA_PKG_SV
`define AMBA_PKG_SV

package amba_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // cac package giao thuc, compile truoc package nay
  import axi_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;

  `include "amba_sys_cfg.sv"
  `include "amba_sys_adapters.sv"
  `include "amba_sys_scoreboard.sv"
  `include "amba_sys_perf.sv"
  `include "amba_sys_env.sv"
  `include "amba_sys_vseq_lib.sv"
  `include "amba_sys_base_test.sv"

endpackage : amba_pkg

`endif
