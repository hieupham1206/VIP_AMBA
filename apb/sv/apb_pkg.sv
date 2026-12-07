// Package cua VIP APB.

`ifndef APB_PKG_SV
`define APB_PKG_SV

`include "apb_if.sv"

package apb_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Kieu du lieu va define
  // Co che loi mong doi (expected error)
  `include "../../common/vip_expect_catcher.svh"   // tim qua +incdir+<p>/sv
  `include "../../common/vip_perf_stats.svh"       // cac so lieu hieu nang dung chung

  `include "apb_types.sv"

  // Cau hinh
  `include "apb_agent_cfg.sv"
  `include "apb_env_cfg.sv"

  // Transaction
  `include "apb_seq_item.sv"
  `include "apb_reg_adapter.sv"

  // Monitor (dung chung cho agent master va slave)
  `include "monitor/apb_monitor.sv"

  // Agent master
  `include "master/apb_master_driver_cb.sv"
  `include "master/apb_master_driver.sv"
  `include "master/apb_master_sequencer.sv"
  `include "master/apb_master_agent.sv"

  // Agent slave
  `include "slave/apb_slave_driver_cb.sv"
  `include "slave/apb_slave_driver.sv"
  `include "slave/apb_slave_sequencer.sv"
  `include "slave/apb_slave_agent.sv"

  // Thu vien sequence
  `include "seq_lib/apb_base_seq.sv"
  `include "seq_lib/apb_master_single_write_seq.sv"
  `include "seq_lib/apb_master_single_read_seq.sv"
  `include "seq_lib/apb_master_write_read_seq.sv"
  `include "seq_lib/apb_master_burst_write_seq.sv"
  `include "seq_lib/apb_master_burst_read_seq.sv"
  `include "seq_lib/apb_master_random_seq.sv"
  `include "seq_lib/apb_master_error_seq.sv"
  `include "seq_lib/apb_master_back2back_seq.sv"
  `include "seq_lib/apb_master_addr_sweep_seq.sv"
  `include "seq_lib/apb_slave_response_seq.sv"
  `include "seq_lib/apb_slave_error_seq.sv"

  // Checker, coverage, scoreboard, performance monitor
  `include "checks/apb_protocol_checker.sv"
  `include "coverage/apb_coverage.sv"
  `include "scoreboard/apb_scoreboard.sv"
  `include "perf/apb_perf_monitor.sv"

  // Environment
  `include "env/apb_virtual_sequencer.sv"
  `include "seq_lib/apb_vseq_lib.sv"
  `include "env/apb_env.sv"

endpackage : apb_pkg

`endif // APB_PKG_SV
