`ifndef AXI_PERF_MONITOR_SV
`define AXI_PERF_MONITOR_SV

// Performance monitor AXI
// Do latency, throughput, muc su dung tren ca 5 kenh AXI.
//
// Cac so lieu theo doi:
//   [Latency]
//     - Latency transaction ghi     : handshake AW -> handshake B
//     - Latency transaction doc     : handshake AR -> handshake RLAST
//     - Thoi gian cho AW / AR       : VALID -> READY
//     - Latency response B          : handshake WLAST -> handshake B
//     - Latency beat R dau tien     : handshake AR -> handshake R dau tien
//   Transaction duoc theo doi theo ID, nen nhieu transaction outstanding
//   (ke ca khong theo thu tu) van do rieng tung cai.
//   [Throughput]
//     - So byte ghi (cac lane WSTRB theo do rong bus that) va so byte doc
//       (2^ARSIZE moi beat), tinh theo chu ky va theo MB/s
//   [Muc su dung]
//     - busy% cua tung kenh (VALID & READY / tong so chu ky)
//   [Outstanding]
//     - So lenh ghi outstanding toi da
//     - So lenh doc outstanding toi da
//   So lieu chung (vip_perf_stats, dinh nghia giong nhau trong ca ba VIP):
//     busy = co handshake W hoac R, stall = co VALID chua co READY tren
//     kenh bat ky, latency AW->B / AR->RLAST theo chieu, histogram,
//     cua so bang thong

class axi_perf_monitor extends uvm_component;
  `uvm_component_utils(axi_perf_monitor)

  virtual axi_if vif;

  // Cau hinh
  bit enable = 1;
  real clock_period_ns = 0; // Tu nhan dien neu bang 0
  int unsigned bus_bytes = 4;                 // data_width / 8 cua bus that (axi_env dat)
  int unsigned id_width  = AXI_MAX_ID_WIDTH;  // so bit ID do DUT lai (axi_env dat)
  vip_perf_stats stats;

  // Bo cong don latency
  // Duong ghi
  real wr_txn_latency_sum, wr_txn_latency_min, wr_txn_latency_max;
  int  wr_txn_count;
  real aw_handshake_sum, aw_handshake_min, aw_handshake_max;
  int  aw_count;
  real b_resp_latency_sum, b_resp_latency_min, b_resp_latency_max;
  int  b_count;

  // Duong doc
  real rd_txn_latency_sum, rd_txn_latency_min, rd_txn_latency_max;
  int  rd_txn_count;
  real ar_handshake_sum, ar_handshake_min, ar_handshake_max;
  int  ar_count;
  real r_first_beat_sum, r_first_beat_min, r_first_beat_max;
  int  r_first_count;

  // Throughput
  int  wr_bytes_total;
  int  rd_bytes_total;
  int  total_cycles;

  // Muc su dung cua kenh
  int  aw_busy_cycles, w_busy_cycles, b_busy_cycles;
  int  ar_busy_cycles, r_busy_cycles;

  // Theo doi outstanding
  int  outstanding_wr, outstanding_rd;
  int  max_outstanding_wr, max_outstanding_rd;

  // Trang thai ben trong: cac transaction dang bay
  typedef struct {
    bit [AXI_MAX_ID_WIDTH-1:0] id;
    longint unsigned           t_addr;    // so thu tu chu ky
    longint unsigned           t_wlast;
    bit                        wlast_done;
    bit                        first_seen;
    int unsigned               beat_bytes;
  } perf_txn_t;
  perf_txn_t wr_q[$];        // cac lenh ghi theo thu tu AW (du lieu ghi AXI4 di theo thu tu AW)
  perf_txn_t rd_q[$];
  longint unsigned early_wlast[$]; // chu ky cua WLAST duoc nhan truoc AW cua no
  longint unsigned cyc;            // bo dem chu ky cua track_transactions

  function new(string name = "axi_perf_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // Khoi tao gia tri min bang so rat lon
    wr_txn_latency_min = 1e30; aw_handshake_min = 1e30; b_resp_latency_min = 1e30;
    rd_txn_latency_min = 1e30; ar_handshake_min = 1e30; r_first_beat_min = 1e30;
    stats = new(get_full_name(), "AXI");
  endfunction

  virtual task run_phase(uvm_phase phase);
    if (!enable) return;

    if (vif == null) `uvm_fatal(get_type_name(), "vif not set by the environment")

    wait (vif.aresetn === 1'b1);

    // Latency dem bang chu ky clock, nen bat dau theo doi ngay; chu ky clock
    // chi can cho so lieu MB/s trong report
    fork
      track_handshake_wait();
      track_transactions();
      track_utilization();
    join_none
    if (clock_period_ns == 0) begin
      realtime t1;
      @(vif.monitor_cb); t1 = $realtime;
      @(vif.monitor_cb);
      clock_period_ns = $realtime - t1;
      `uvm_info(get_type_name(), $sformatf("Auto-detected clock period: %.1f ns", clock_period_ns), UVM_LOW)
    end
    stats.clk_ns = clock_period_ns;
  endtask

  // Thoi gian cho handshake AW / AR (VALID -> READY)
  virtual task track_handshake_wait();
    fork
      forever begin
        int n;
        @(vif.monitor_cb);
        if (vif.monitor_cb.awvalid && !vif.monitor_cb.awready) begin
          n = 0;
          while (!(vif.monitor_cb.awvalid && vif.monitor_cb.awready)) begin @(vif.monitor_cb); n++; end
          update_stat(aw_handshake_sum, aw_handshake_min, aw_handshake_max, aw_count, n);
        end else if (vif.monitor_cb.awvalid && vif.monitor_cb.awready) begin
          update_stat(aw_handshake_sum, aw_handshake_min, aw_handshake_max, aw_count, 0);
        end
      end
      forever begin
        int n;
        @(vif.monitor_cb);
        if (vif.monitor_cb.arvalid && !vif.monitor_cb.arready) begin
          n = 0;
          while (!(vif.monitor_cb.arvalid && vif.monitor_cb.arready)) begin @(vif.monitor_cb); n++; end
          update_stat(ar_handshake_sum, ar_handshake_min, ar_handshake_max, ar_count, n);
        end else if (vif.monitor_cb.arvalid && vif.monitor_cb.arready) begin
          update_stat(ar_handshake_sum, ar_handshake_min, ar_handshake_max, ar_count, 0);
        end
      end
    join
  endtask

  function bit [AXI_MAX_ID_WIDTH-1:0] mask_id(bit [AXI_MAX_ID_WIDTH-1:0] id);
    return (id_width >= AXI_MAX_ID_WIDTH) ? id : (id & ((1 << id_width) - 1));
  endfunction

  // Chi so transaction ma response thuoc ve: phan tu hop le cu nhat co cung ID,
  // neu khong co thi phan tu hop le cu nhat (bridge va slave AXI4-Lite co the khong tra ID)
  function int find_txn(ref perf_txn_t q[$], input bit [AXI_MAX_ID_WIDTH-1:0] id, input bit need_wlast);
    int fallback = -1;
    foreach (q[i]) begin
      if (need_wlast && !q[i].wlast_done) continue;
      if (q[i].id == id) return i;
      if (fallback < 0) fallback = i;
    end
    return fallback;
  endfunction

  // Latency transaction ghi / doc, throughput, outstanding
  virtual task track_transactions();
    forever begin
      @(vif.monitor_cb);
      cyc++;
      if (!vif.aresetn) begin
        wr_q.delete(); rd_q.delete(); early_wlast.delete();
        continue;
      end

      // AW: mo mot lenh ghi
      if (vif.monitor_cb.awvalid && vif.monitor_cb.awready) begin
        perf_txn_t t;
        t.id     = mask_id(vif.monitor_cb.awid);
        t.t_addr = cyc;
        if (early_wlast.size() > 0) begin
          t.wlast_done = 1;
          t.t_wlast    = early_wlast.pop_front();
        end
        wr_q.push_back(t);
        if (wr_q.size() > max_outstanding_wr) max_outstanding_wr = wr_q.size();
        stats.outstanding(wr_q.size() + rd_q.size());
      end

      // W: dem so byte co strobe; WLAST hoan tat du lieu cho lenh ghi cu nhat con dang doi
      if (vif.monitor_cb.wvalid && vif.monitor_cb.wready) begin
        int nb = 0;
        for (int i = 0; i < bus_bytes && i < AXI_MAX_STRB_WIDTH; i++)
          if (vif.monitor_cb.wstrb[i] === 1'b1) nb++;
        wr_bytes_total += nb;
        stats.add_bytes(1, nb);
        if (vif.monitor_cb.wlast) begin
          int k = -1;
          foreach (wr_q[i]) if (!wr_q[i].wlast_done) begin k = i; break; end
          if (k >= 0) begin wr_q[k].wlast_done = 1; wr_q[k].t_wlast = cyc; end
          else early_wlast.push_back(cyc);
        end
      end

      // B: dong mot lenh ghi
      if (vif.monitor_cb.bvalid && vif.monitor_cb.bready) begin
        int k = find_txn(wr_q, mask_id(vif.monitor_cb.bid), 1);
        if (k >= 0) begin
          update_stat(wr_txn_latency_sum, wr_txn_latency_min, wr_txn_latency_max, wr_txn_count,
                      cyc - wr_q[k].t_addr);
          update_stat(b_resp_latency_sum, b_resp_latency_min, b_resp_latency_max, b_count,
                      cyc - wr_q[k].t_wlast);
          stats.add_latency(1, cyc - wr_q[k].t_addr);
          wr_q.delete(k);
        end
      end

      // AR: mo mot lenh doc
      if (vif.monitor_cb.arvalid && vif.monitor_cb.arready) begin
        perf_txn_t t;
        t.id         = mask_id(vif.monitor_cb.arid);
        t.t_addr     = cyc;
        t.beat_bytes = ((1 << vif.monitor_cb.arsize) < bus_bytes) ? (1 << vif.monitor_cb.arsize) : bus_bytes;
        rd_q.push_back(t);
        if (rd_q.size() > max_outstanding_rd) max_outstanding_rd = rd_q.size();
        stats.outstanding(wr_q.size() + rd_q.size());
      end

      // R: so byte moi beat, latency beat dau, dong lenh doc khi co RLAST
      if (vif.monitor_cb.rvalid && vif.monitor_cb.rready) begin
        int k = find_txn(rd_q, mask_id(vif.monitor_cb.rid), 0);
        if (k >= 0) begin
          rd_bytes_total += rd_q[k].beat_bytes;
          stats.add_bytes(0, rd_q[k].beat_bytes);
          if (!rd_q[k].first_seen) begin
            rd_q[k].first_seen = 1;
            update_stat(r_first_beat_sum, r_first_beat_min, r_first_beat_max, r_first_count,
                        cyc - rd_q[k].t_addr);
          end
          if (vif.monitor_cb.rlast) begin
            update_stat(rd_txn_latency_sum, rd_txn_latency_min, rd_txn_latency_max, rd_txn_count,
                        cyc - rd_q[k].t_addr);
            stats.add_latency(0, cyc - rd_q[k].t_addr);
            rd_q.delete(k);
          end
        end
      end
    end
  endtask

  // Theo doi muc su dung kenh
  virtual task track_utilization();
    forever begin
      @(vif.monitor_cb);
      if (!vif.aresetn) continue;

      total_cycles++;

      if (vif.monitor_cb.awvalid && vif.monitor_cb.awready) aw_busy_cycles++;
      if (vif.monitor_cb.wvalid  && vif.monitor_cb.wready)  w_busy_cycles++;
      if (vif.monitor_cb.bvalid  && vif.monitor_cb.bready)  b_busy_cycles++;
      if (vif.monitor_cb.arvalid && vif.monitor_cb.arready) ar_busy_cycles++;
      if (vif.monitor_cb.rvalid  && vif.monitor_cb.rready)  r_busy_cycles++;
      stats.tick((vif.monitor_cb.wvalid && vif.monitor_cb.wready) || (vif.monitor_cb.rvalid && vif.monitor_cb.rready),
                 (vif.monitor_cb.awvalid === 1'b1 && vif.monitor_cb.awready !== 1'b1) ||
                 (vif.monitor_cb.wvalid  === 1'b1 && vif.monitor_cb.wready  !== 1'b1) ||
                 (vif.monitor_cb.bvalid  === 1'b1 && vif.monitor_cb.bready  !== 1'b1) ||
                 (vif.monitor_cb.arvalid === 1'b1 && vif.monitor_cb.arready !== 1'b1) ||
                 (vif.monitor_cb.rvalid  === 1'b1 && vif.monitor_cb.rready  !== 1'b1));
    end
  endtask

  // Ham tien ich: cap nhat min/max/sum/count
  function void update_stat(ref real sum, ref real min_val, ref real max_val, ref int count, input real val);
    sum += val;
    count++;
    if (val < min_val) min_val = val;
    if (val > max_val) max_val = val;
  endfunction

  // Report phase - in tom tat hieu nang
  virtual function void report_phase(uvm_phase phase);
    real wr_avg, rd_avg, aw_avg, ar_avg, b_avg, r1_avg;
    real wr_tp, rd_tp;
    real aw_util, w_util, b_util, ar_util, r_util;

    super.report_phase(phase);

    if (!enable || total_cycles == 0) return;
    if ($test$plusargs("VIP_PERF_RAW")) `uvm_info("PERF_RAW", stats.raw_str(), UVM_NONE)

    `uvm_info(get_type_name(), "\n", UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
    `uvm_info(get_type_name(), "|              AXI PERFORMANCE MONITOR REPORT                  |", UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)

    // Latency ghi
    `uvm_info(get_type_name(), "|  WRITE PATH LATENCY (cycles)                                 |", UVM_NONE)
    `uvm_info(get_type_name(), "|  ----------------------------------                          |", UVM_NONE)
    if (wr_txn_count > 0) begin
      wr_avg = wr_txn_latency_sum / wr_txn_count;
      `uvm_info(get_type_name(), $sformatf("|  Full Write (AW->B):  AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", wr_avg, wr_txn_latency_min, wr_txn_latency_max, wr_txn_count), UVM_NONE)
    end
    if (aw_count > 0) begin
      aw_avg = aw_handshake_sum / aw_count;
      `uvm_info(get_type_name(), $sformatf("|  AW Handshake Wait:  AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", aw_avg, aw_handshake_min, aw_handshake_max, aw_count), UVM_NONE)
    end
    if (b_count > 0) begin
      b_avg = b_resp_latency_sum / b_count;
      `uvm_info(get_type_name(), $sformatf("|  B Response (W->B):   AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", b_avg, b_resp_latency_min, b_resp_latency_max, b_count), UVM_NONE)
    end

    // Latency doc
    `uvm_info(get_type_name(), "|                                                              |", UVM_NONE)
    `uvm_info(get_type_name(), "|  READ PATH LATENCY (cycles)                                  |", UVM_NONE)
    `uvm_info(get_type_name(), "|  ----------------------------------                          |", UVM_NONE)
    if (rd_txn_count > 0) begin
      rd_avg = rd_txn_latency_sum / rd_txn_count;
      `uvm_info(get_type_name(), $sformatf("|  Full Read (AR->RLAST): AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", rd_avg, rd_txn_latency_min, rd_txn_latency_max, rd_txn_count), UVM_NONE)
    end
    if (ar_count > 0) begin
      ar_avg = ar_handshake_sum / ar_count;
      `uvm_info(get_type_name(), $sformatf("|  AR Handshake Wait:    AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", ar_avg, ar_handshake_min, ar_handshake_max, ar_count), UVM_NONE)
    end
    if (r_first_count > 0) begin
      r1_avg = r_first_beat_sum / r_first_count;
      `uvm_info(get_type_name(), $sformatf("|  First R Beat Latency: AVG=%.1f  MIN=%.1f  MAX=%.1f  N=%0d", r1_avg, r_first_beat_min, r_first_beat_max, r_first_count), UVM_NONE)
    end

    // Throughput
    `uvm_info(get_type_name(), "|                                                              |", UVM_NONE)
    `uvm_info(get_type_name(), "|  THROUGHPUT                                                  |", UVM_NONE)
    `uvm_info(get_type_name(), "|  ----------------------------------                          |", UVM_NONE)
    wr_tp = (total_cycles > 0) ? (1.0 * wr_bytes_total / total_cycles) : 0;
    rd_tp = (total_cycles > 0) ? (1.0 * rd_bytes_total / total_cycles) : 0;
    `uvm_info(get_type_name(), $sformatf("|  Write: %0d bytes in %0d cycles = %.3f bytes/cycle (%.1f MB/s)", wr_bytes_total, total_cycles, wr_tp, wr_tp * 1000.0 / clock_period_ns), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Read:  %0d bytes in %0d cycles = %.3f bytes/cycle (%.1f MB/s)", rd_bytes_total, total_cycles, rd_tp, rd_tp * 1000.0 / clock_period_ns), UVM_NONE)

    // Muc su dung kenh
    `uvm_info(get_type_name(), "|                                                              |", UVM_NONE)
    `uvm_info(get_type_name(), "|  CHANNEL UTILIZATION                                         |", UVM_NONE)
    `uvm_info(get_type_name(), "|  ----------------------------------                          |", UVM_NONE)
    aw_util = 100.0 * aw_busy_cycles / total_cycles;
    w_util  = 100.0 * w_busy_cycles  / total_cycles;
    b_util  = 100.0 * b_busy_cycles  / total_cycles;
    ar_util = 100.0 * ar_busy_cycles / total_cycles;
    r_util  = 100.0 * r_busy_cycles  / total_cycles;
    `uvm_info(get_type_name(), $sformatf("|  AW: %5.1f%%  W: %5.1f%%  B: %5.1f%%  AR: %5.1f%%  R: %5.1f%%", aw_util, w_util, b_util, ar_util, r_util), UVM_NONE)

    // Outstanding
    `uvm_info(get_type_name(), "|                                                              |", UVM_NONE)
    `uvm_info(get_type_name(), "|  OUTSTANDING TRANSACTIONS                                    |", UVM_NONE)
    `uvm_info(get_type_name(), "|  ----------------------------------                          |", UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Max Outstanding Writes: %0d", max_outstanding_wr), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Max Outstanding Reads:  %0d", max_outstanding_rd), UVM_NONE)
    `uvm_info(get_type_name(), "|                                                              |", UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Data utilization %.1f%%, stall %.1f%% (longest %0d cycles), peak window %.1f MB/s",
              stats.util_pct(), stats.stall_pct(), stats.max_stall_run, stats.peak_win_mbps()), UVM_NONE)
    `uvm_info(get_type_name(), $sformatf("|  Latency histogram (<2,<4,..,<128,>=128): WR %s  RD %s", stats.hist_str(1), stats.hist_str(0)), UVM_NONE)
    `uvm_info(get_type_name(), "================================================================", UVM_NONE)
  endfunction

endclass

`endif
