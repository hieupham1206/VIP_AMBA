// Package cua VIP AXI.

`ifndef AXI_PKG_SV
`define AXI_PKG_SV

package axi_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Co che loi mong doi (expected error)
  `include "../../common/vip_expect_catcher.svh"   // tim qua +incdir+<p>/sv
  `include "../../common/vip_perf_stats.svh"       // cac so lieu hieu nang dung chung

  `include "axi_types.sv"

  // Cau hinh
  `include "axi_agent_cfg.sv"
  `include "axi_env_cfg.sv"

  // Transaction
  `include "axi_seq_item.sv"
  `include "axi_reg_adapter.sv"

  // Monitor (dung chung cho agent master va slave)
  `include "monitor/axi_monitor.sv"

  // Agent master
  `include "master/axi_master_driver_cb.sv"
  `include "master/axi_master_driver.sv"
  `include "master/axi_master_sequencer.sv"
  `include "master/axi_master_agent.sv"

  // Agent slave
  `include "slave/axi_slave_driver_cb.sv"
  `include "slave/axi_slave_driver.sv"
  `include "slave/axi_slave_sequencer.sv"
  `include "slave/axi_slave_agent.sv"

  // Thu vien sequence
  `include "seq_lib/axi_base_seq.sv"
  `include "seq_lib/axi_master_base_seq.sv"
  `include "seq_lib/axi_slave_seq_lib.sv"
  `include "seq_lib/axi_ooo_seq.sv"
  `include "seq_lib/axi_exclusive_seq.sv"
  `include "seq_lib/axi_lite_seq.sv"
  `include "seq_lib/axi_wrap_seq.sv"
  `include "seq_lib/axi_unaligned_narrow_seq.sv"
  `include "seq_lib/axi_random_burst_seq.sv"

  // Checker, coverage, scoreboard, performance monitor
  `include "checks/axi_protocol_checker.sv"
  `include "coverage/axi_coverage.sv"
  `include "scoreboard/axi_scoreboard.sv"
  `include "perf/axi_perf_monitor.sv"

  // Environment
  `include "env/axi_virtual_sequencer.sv"
  `include "seq_lib/axi_vseq_lib.sv"
  `include "env/axi_env.sv"

endpackage : axi_pkg

`endif // AXI_PKG_SV
