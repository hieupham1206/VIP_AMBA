// Package cua VIP AHB.

`ifndef AHB_PKG_SV
`define AHB_PKG_SV

package ahb_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Co che loi mong doi (expected error)
  `include "../../common/vip_expect_catcher.svh"   // tim qua +incdir+<p>/sv
  `include "../../common/vip_perf_stats.svh"       // cac so lieu hieu nang dung chung

  `include "ahb_types.sv"

  // Cau hinh
  `include "ahb_agent_cfg.sv"
  `include "ahb_env_cfg.sv"

  // Transaction
  `include "ahb_seq_item.sv"
  `include "ahb_reg_adapter.sv"

  // Monitor (dung chung cho agent master va slave)
  `include "monitor/ahb_monitor.sv"

  // Agent master
  `include "master/ahb_master_driver_cb.sv"
  `include "master/ahb_master_driver.sv"
  `include "master/ahb_master_sequencer.sv"
  `include "master/ahb_master_agent.sv"

  // Agent slave
  `include "slave/ahb_slave_driver_cb.sv"
  `include "slave/ahb_slave_driver.sv"
  `include "slave/ahb_slave_sequencer.sv"
  `include "slave/ahb_slave_agent.sv"

  // Thu vien sequence
  `include "seq_lib/ahb_base_seq.sv"
  `include "seq_lib/ahb_master_seq_lib.sv"
  `include "seq_lib/ahb_multi_size_seq.sv"
  `include "seq_lib/ahb_slave_seq_lib.sv"
  `include "seq_lib/ahb_random_burst_seq.sv"

  // Checker, coverage, scoreboard, performance monitor
  `include "checks/ahb_protocol_checker.sv"
  `include "coverage/ahb_coverage.sv"
  `include "scoreboard/ahb_scoreboard.sv"
  `include "perf/ahb_perf_monitor.sv"

  // Environment
  `include "env/ahb_virtual_sequencer.sv"
  `include "seq_lib/ahb_vseq_lib.sv"
  `include "env/ahb_env.sv"

endpackage : ahb_pkg

`endif // AHB_PKG_SV
