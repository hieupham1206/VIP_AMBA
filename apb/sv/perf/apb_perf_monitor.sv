`ifndef APB_PERF_MONITOR_SV
`define APB_PERF_MONITOR_SV

// Performance monitor APB (so lieu nam trong vip_perf_stats, dung chung cho
// ca ba VIP). Mot transfer = tu chu ky SETUP toi chu ky ACCESS co PREADY = 1,
// xet o moi chu ky (cac transfer lien tiep deu duoc dem).
//   latency   SETUP -> ACCESS xong (1 = khong wait state), tach theo chieu
//   busy      PSEL cao
//   stall     ACCESS voi PREADY thap (wait state)
//   bytes     ghi: so byte co strobe (APB4), doc va ghi APB3: bang do rong bus

class apb_perf_monitor extends uvm_component;
  `uvm_component_utils(apb_perf_monitor)

  virtual apb_if vif;
  bit            enable = 1;
  int unsigned   bus_bytes = 4;          // data_width / 8 cua bus that (apb_env dat)
  real           clock_period_ns = 0;    // tu nhan dien neu bang 0
  vip_perf_stats stats;

  function new(string name = "apb_perf_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    stats = new(get_full_name(), "APB");
  endfunction

  virtual task run_phase(uvm_phase phase);
    if (!enable) return;
    if (vif == null) `uvm_fatal(get_type_name(), "vif not set by the environment")
    wait (vif.PRESETn === 1'b1);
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
    longint unsigned cyc = 0, setup_cyc = 0;
    forever begin
      bit sel, en, rdy;
      @(vif.monitor_cb);
      cyc++;
      if (!vif.PRESETn) continue;
      sel = (vif.monitor_cb.PSEL === 1'b1);
      en  = (vif.monitor_cb.PENABLE === 1'b1);
      rdy = (vif.monitor_cb.PREADY === 1'b1);
      if (sel && !en) setup_cyc = cyc;
      if (sel && en && rdy) begin
        int nb = 0;
        bit wr = (vif.monitor_cb.PWRITE === 1'b1);
        if (wr) for (int i = 0; i < bus_bytes && i < APB_MAX_STRB_WIDTH; i++) if (vif.monitor_cb.PSTRB[i] === 1'b1) nb++;
        stats.add_latency(wr, cyc - setup_cyc);
        stats.add_bytes(wr, (nb > 0) ? nb : bus_bytes);
      end
      stats.tick(sel, sel && en && !rdy);
      stats.outstanding(sel);
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (!enable || stats.cycles == 0) return;
    if ($test$plusargs("VIP_PERF_RAW")) `uvm_info("PERF_RAW", stats.raw_str(), UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
    `uvm_info(get_type_name(), "|              APB PERFORMANCE MONITOR REPORT                  |", UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
    if (stats.wr_count)
      `uvm_info(get_type_name(), $sformatf("|  Write transfers: %0d, latency AVG=%.1f MIN=%0d MAX=%0d (PREADY wait AVG=%.1f)",
                stats.wr_count, stats.wr_lat_avg(), stats.wr_lat_min, stats.wr_lat_max, stats.wr_lat_avg() - 1), UVM_NONE)
    if (stats.rd_count)
      `uvm_info(get_type_name(), $sformatf("|  Read transfers:  %0d, latency AVG=%.1f MIN=%0d MAX=%0d (PREADY wait AVG=%.1f)",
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
