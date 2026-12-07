`ifndef AHB_PERF_MONITOR_SV
`define AHB_PERF_MONITOR_SV

// Performance monitor AHB (so lieu nam trong vip_perf_stats, dung chung cho
// ca ba VIP). Co tinh den pipeline: o moi canh co HREADY = 1, transfer dang o
// data phase ket thuc va address phase NONSEQ/SEQ tren bus duoc nhan.
// Tren bus phia slave (sau decoder hoac interconnect) chi dem
// transfer co HSEL = 1.
//   latency   tu luc address duoc nhan -> data phase xong (1 = khong wait state),
//             tach theo chieu; wait state = latency - 1
//   busy      co data phase cua bus nay ket thuc
//   stall     data phase cua bus nay bi keo dai (HREADY thap)
//   bytes     2^HSIZE moi transfer xong, tach theo chieu

class ahb_perf_monitor extends uvm_component;
  `uvm_component_utils(ahb_perf_monitor)

  virtual ahb_if vif;
  bit            enable = 1;
  real           clock_period_ns = 0;    // tu nhan dien neu bang 0
  vip_perf_stats stats;

  function new(string name = "ahb_perf_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    stats = new(get_full_name(), "AHB");
  endfunction

  virtual task run_phase(uvm_phase phase);
    if (!enable) return;
    if (vif == null) `uvm_fatal(get_type_name(), "vif not set by the environment")
    wait (vif.HRESETn === 1'b1);
    fork track(); join_none
    if (clock_period_ns == 0) begin
      realtime t1;
      @(vif.monitor_cb); t1 = $realtime;
      @(vif.monitor_cb);
      clock_period_ns = $realtime - t1;
    end
    stats.clk_ns = clock_period_ns;
  endtask

  virtual task track();
    longint unsigned cyc = 0, dp_cyc = 0;
    bit              dp_valid = 0, dp_wr;
    bit [2:0]        dp_size;
    forever begin
      bit busy = 0, stall = 0;
      @(vif.monitor_cb);
      cyc++;
      if (!vif.HRESETn) begin dp_valid = 0; continue; end
      if (vif.monitor_cb.HREADY === 1'b1) begin
        if (dp_valid) begin
          stats.add_latency(dp_wr, cyc - dp_cyc);
          stats.add_bytes(dp_wr, 1 << dp_size);
          busy = 1;
        end
        dp_valid = (vif.monitor_cb.HTRANS == 2'b10 || vif.monitor_cb.HTRANS == 2'b11) && vif.monitor_cb.HSEL !== 1'b0;
        dp_wr    = vif.monitor_cb.HWRITE;
        dp_size  = vif.monitor_cb.HSIZE;
        dp_cyc   = cyc;
      end else
        stall = dp_valid;
      stats.tick(busy, stall);
      stats.outstanding(dp_valid);
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (!enable || stats.cycles == 0) return;
    if ($test$plusargs("VIP_PERF_RAW")) `uvm_info("PERF_RAW", stats.raw_str(), UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
    `uvm_info(get_type_name(), "|              AHB PERFORMANCE MONITOR REPORT                  |", UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
    if (stats.wr_count)
      `uvm_info(get_type_name(), $sformatf("|  Write transfers: %0d, latency AVG=%.1f MIN=%0d MAX=%0d (wait states AVG=%.1f)",
                stats.wr_count, stats.wr_lat_avg(), stats.wr_lat_min, stats.wr_lat_max, stats.wr_lat_avg() - 1), UVM_NONE)
    if (stats.rd_count)
      `uvm_info(get_type_name(), $sformatf("|  Read transfers:  %0d, latency AVG=%.1f MIN=%0d MAX=%0d (wait states AVG=%.1f)",
                stats.rd_count, stats.rd_lat_avg(), stats.rd_lat_min, stats.rd_lat_max, stats.rd_lat_avg() - 1), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Throughput: WR %0d B (%.1f MB/s), RD %0d B (%.1f MB/s) in %0d cycles",
              stats.wr_bytes, stats.mbps(stats.wr_bytes), stats.rd_bytes, stats.mbps(stats.rd_bytes), stats.cycles), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Bus utilization %.1f%%, stall %.1f%% (longest %0d cycles), peak window %.1f MB/s",
              stats.util_pct(), stats.stall_pct(), stats.max_stall_run, stats.peak_win_mbps()), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Latency histogram (<2,<4,..,<128,>=128): WR %s  RD %s", stats.hist_str(1), stats.hist_str(0)), UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
  endfunction

endclass

`endif
