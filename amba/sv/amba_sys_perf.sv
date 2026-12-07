// Report hieu nang toan he.

`ifndef AMBA_SYS_PERF_SV
`define AMBA_SYS_PERF_SV

typedef class amba_sys_env;

// ban sao cac so lieu chung (moi package VIP deu co class nay)
`define AMBA_PERF_COPY(R, S) begin \
  R.valid = 1; R.clk_ns = S.clk_ns; R.window = S.window; R.cycles = S.cycles; R.busy = S.busy; \
  R.stall = S.stall; R.max_stall = S.max_stall_run; R.wr_bytes = S.wr_bytes; R.rd_bytes = S.rd_bytes; \
  R.wr_count = S.wr_count; R.rd_count = S.rd_count; R.wr_lat_avg = S.wr_lat_avg(); R.rd_lat_avg = S.rd_lat_avg(); \
  R.wr_lat_max = S.wr_lat_max; R.rd_lat_max = S.rd_lat_max; R.outstanding = S.max_outstanding; \
  R.wr_mbps = S.mbps(S.wr_bytes); R.rd_mbps = S.mbps(S.rd_bytes); R.util = S.util_pct(); R.stall_pct = S.stall_pct(); \
  R.peak_mbps = S.peak_win_mbps(); R.hist_wr = S.hist_str(1); R.hist_rd = S.hist_str(0); R.win = S.win_bytes; \
end

class amba_sys_perf extends uvm_component;
  `uvm_component_utils(amba_sys_perf)

  typedef struct {
    bit              valid;
    string           port, proto, role;
    real             clk_ns;
    int unsigned     window;
    longint unsigned cycles, busy, stall, max_stall, wr_bytes, rd_bytes, wr_count, rd_count;
    real             wr_lat_avg, rd_lat_avg;
    longint unsigned wr_lat_max, rd_lat_max;
    int unsigned     outstanding;
    real             wr_mbps, rd_mbps, util, stall_pct, peak_mbps;
    string           hist_wr, hist_rd, flags;
    longint unsigned win[$];
  } rec_t;

  amba_sys_cfg cfg;
  amba_sys_env env;
  rec_t        recs[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void collect();
    recs.delete();
    foreach (cfg.ports[i]) begin
      amba_port_cfg p = cfg.ports[i];
      rec_t r;
      r.valid = 0;
      case (p.proto)
        AMBA_AXI: if (env.axi_e[i] != null && env.axi_e[i].perf_mon != null) `AMBA_PERF_COPY(r, env.axi_e[i].perf_mon.stats)
        AMBA_AHB: if (env.ahb_e[i] != null && env.ahb_e[i].perf_mon != null) `AMBA_PERF_COPY(r, env.ahb_e[i].perf_mon.stats)
        AMBA_APB: if (env.apb_e[i] != null && env.apb_e[i].perf_mon != null) `AMBA_PERF_COPY(r, env.apb_e[i].perf_mon.stats)
      endcase
      if (!r.valid || r.cycles == 0) continue;
      r.port  = p.name;
      r.proto = (p.proto == AMBA_AXI) ? "AXI" : (p.proto == AMBA_AHB) ? "AHB" : "APB";
      r.role  = p.role.name().substr(5, p.role.name().len() - 1);
      r.flags = "";
      if (r.wr_count + r.rd_count == 0)      r.flags = " idle";
      else begin
        if (r.util >= cfg.perf_hot_util)       r.flags = {r.flags, " HOT"};
        if (r.stall_pct >= cfg.perf_hot_stall) r.flags = {r.flags, " STALL"};
      end
      recs.push_back(r);
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    int hot = 0, i_util = -1, i_stall = -1, i_lat = -1;
    real ns = $realtime;
    super.report_phase(phase);
    collect();
    if (recs.size() == 0) return;
    `uvm_info("AMBA_SYS_PERF", "------------------------------------------------------------------------------------------------------------------", UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", "                                    AMBA SYSTEM PERFORMANCE (every observed bus)", UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", "------------------------------------------------------------------------------------------------------------------", UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", " port        bus role     WR MB/s  RD MB/s  util%  stall% longest  WR lat avg/max  RD lat avg/max  outst  peak MB/s  flags", UVM_NONE)
    foreach (recs[k]) begin
      rec_t r = recs[k];
      `uvm_info("AMBA_SYS_PERF", $sformatf(" %-11s %-3s %-8s %8.1f %8.1f %6.1f %6.1f %7d  %7.1f /%5d  %7.1f /%5d  %5d %10.1f %s",
                r.port, r.proto, r.role, r.wr_mbps, r.rd_mbps, r.util, r.stall_pct, r.max_stall,
                r.wr_lat_avg, r.wr_lat_max, r.rd_lat_avg, r.rd_lat_max, r.outstanding, r.peak_mbps, r.flags), UVM_NONE)
      if (r.flags == " idle") continue;
      if (r.flags != "") hot++;
      if (i_util  < 0 || r.util > recs[i_util].util) i_util = k;
      if (i_stall < 0 || r.stall_pct > recs[i_stall].stall_pct) i_stall = k;
      if (i_lat   < 0 || (r.wr_lat_max > r.rd_lat_max ? r.wr_lat_max : r.rd_lat_max) >
                         (recs[i_lat].wr_lat_max > recs[i_lat].rd_lat_max ? recs[i_lat].wr_lat_max : recs[i_lat].rd_lat_max)) i_lat = k;
    end
    `uvm_info("AMBA_SYS_PERF", $sformatf(" latency histograms (transactions with latency <2,<4,<8,..,<128,>=128 cycles):"), UVM_NONE)
    foreach (recs[k])
      if (recs[k].flags != " idle")
        `uvm_info("AMBA_SYS_PERF", $sformatf("   %-11s WR %s   RD %s", recs[k].port, recs[k].hist_wr, recs[k].hist_rd), UVM_NONE)
    if (i_util < 0) return;
    `uvm_info("AMBA_SYS_PERF", " bottleneck analysis:", UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", $sformatf("   most loaded bus  : %s (utilization %.1f%%)", recs[i_util].port, recs[i_util].util), UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", $sformatf("   most stalled bus : %s (stall %.1f%% of the cycles, longest stall %0d cycles)",
              recs[i_stall].port, recs[i_stall].stall_pct, recs[i_stall].max_stall), UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", $sformatf("   highest latency  : %s (WR max %0d, RD max %0d cycles)",
              recs[i_lat].port, recs[i_lat].wr_lat_max, recs[i_lat].rd_lat_max), UVM_NONE)
    `uvm_info("AMBA_SYS_PERF", $sformatf("   hot spots        : %0d bus(es) above the limits (utilization >= %.0f%%, stall >= %.0f%%)",
              hot, cfg.perf_hot_util, cfg.perf_hot_stall), UVM_NONE)
    if (env.scoreboard != null && ns > 0) begin
      `uvm_info("AMBA_SYS_PERF", " bandwidth per region of the address map (bytes moved by the masters):", UVM_NONE)
      foreach (cfg.regions[r])
        if (env.scoreboard.region_wr[r] + env.scoreboard.region_rd[r] > 0)
          `uvm_info("AMBA_SYS_PERF", $sformatf("   %-14s -> %-8s  WR %8d B %8.2f MB/s   RD %8d B %8.2f MB/s", cfg.regions[r].name,
                    cfg.ports[cfg.regions[r].port].name, env.scoreboard.region_wr[r], 1000.0 * env.scoreboard.region_wr[r] / ns,
                    env.scoreboard.region_rd[r], 1000.0 * env.scoreboard.region_rd[r] / ns), UVM_NONE)
    end
    `uvm_info("AMBA_SYS_PERF", "------------------------------------------------------------------------------------------------------------------", UVM_NONE)
    if (cfg.perf_csv || $test$plusargs("AMBA_PERF_CSV")) write_csv();
  endfunction

  function void write_csv();
    string tn = uvm_root::get().find("uvm_test_top").get_type_name();
    string f1 = {"amba_perf_", tn, ".csv"}, f2 = {"amba_perf_timeline_", tn, ".csv"};
    int fd = $fopen(f1, "w");
    int nwin = 0;
    if (fd) begin
      $fwrite(fd, "port,bus,role,cycles,wr_bytes,rd_bytes,wr_mbps,rd_mbps,util_pct,stall_pct,longest_stall,wr_count,wr_lat_avg,wr_lat_max,rd_count,rd_lat_avg,rd_lat_max,outstanding,peak_mbps,flags\n");
      foreach (recs[k]) begin
        rec_t r = recs[k];
        $fwrite(fd, "%s,%s,%s,%0d,%0d,%0d,%.2f,%.2f,%.2f,%.2f,%0d,%0d,%.2f,%0d,%0d,%.2f,%0d,%0d,%.2f,%s\n", r.port, r.proto, r.role,
                r.cycles, r.wr_bytes, r.rd_bytes, r.wr_mbps, r.rd_mbps, r.util, r.stall_pct, r.max_stall, r.wr_count, r.wr_lat_avg,
                r.wr_lat_max, r.rd_count, r.rd_lat_avg, r.rd_lat_max, r.outstanding, r.peak_mbps, r.flags);
      end
      $fclose(fd);
    end
    fd = $fopen(f2, "w");
    if (fd) begin
      $fwrite(fd, "window_start_cycle");
      foreach (recs[k]) begin $fwrite(fd, ",%s_MBps", recs[k].port); if (recs[k].win.size() > nwin) nwin = recs[k].win.size(); end
      $fwrite(fd, "\n");
      for (int w = 0; w < nwin; w++) begin
        $fwrite(fd, "%0d", w * recs[0].window);
        foreach (recs[k])
          $fwrite(fd, ",%.2f", (w < recs[k].win.size() && recs[k].clk_ns > 0) ?
                               1000.0 * recs[k].win[w] / (recs[k].window * recs[k].clk_ns) : 0.0);
        $fwrite(fd, "\n");
      end
      $fclose(fd);
    end
    `uvm_info("AMBA_SYS_PERF", $sformatf(" performance tables written: %s, %s", f1, f2), UVM_NONE)
  endfunction
endclass : amba_sys_perf

`endif // AMBA_SYS_PERF_SV
