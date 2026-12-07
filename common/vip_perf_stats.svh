// So lieu hieu nang cua mot bus, dinh nghia giong nhau cho ca ba VIP.

class vip_perf_stats;
  string           name;
  string           proto;
  real             clk_ns = 0;            // chu ky clock (cho so lieu MB/s)
  int unsigned     window = 1000;         // so chu ky moi cua so bang thong (0: tat)

  longint unsigned cycles, busy, stall, max_stall_run, stall_run;
  longint unsigned wr_bytes, rd_bytes, wr_count, rd_count;
  longint unsigned wr_lat_sum, rd_lat_sum, wr_lat_min = '1, rd_lat_min = '1, wr_lat_max, rd_lat_max;
  int unsigned     wr_hist[8], rd_hist[8];
  int unsigned     max_outstanding;
  longint unsigned win_bytes[$];          // so byte cua moi cua so da xong
  longint unsigned cur_win_bytes;
  int unsigned     cur_win_cycles;

  function new(string name = "", string proto = "");
    this.name  = name;
    this.proto = proto;
  endfunction

  // moi chu ky quan sat goi mot lan
  function void tick(bit is_busy, bit is_stall);
    cycles++;
    if (is_busy) busy++;
    if (is_stall) begin
      stall++;
      stall_run++;
      if (stall_run > max_stall_run) max_stall_run = stall_run;
    end else stall_run = 0;
    if (window != 0 && ++cur_win_cycles == window) begin
      win_bytes.push_back(cur_win_bytes);
      cur_win_bytes  = 0;
      cur_win_cycles = 0;
    end
  endfunction

  function void add_bytes(bit wr, longint unsigned n);
    if (wr) wr_bytes += n; else rd_bytes += n;
    cur_win_bytes += n;
  endfunction

  static function int bucket(longint unsigned lat);
    int b = 0;
    while (b < 7 && lat >= (64'd2 << b)) b++;
    return b;
  endfunction

  function void add_latency(bit wr, longint unsigned lat);
    if (wr) begin
      wr_count++;  wr_lat_sum += lat;
      if (lat < wr_lat_min) wr_lat_min = lat;
      if (lat > wr_lat_max) wr_lat_max = lat;
      wr_hist[bucket(lat)]++;
    end else begin
      rd_count++;  rd_lat_sum += lat;
      if (lat < rd_lat_min) rd_lat_min = lat;
      if (lat > rd_lat_max) rd_lat_max = lat;
      rd_hist[bucket(lat)]++;
    end
  endfunction

  function void outstanding(int unsigned n);
    if (n > max_outstanding) max_outstanding = n;
  endfunction

  // so lieu suy ra
  function real mbps(longint unsigned bytes);   // MB/s tren cac chu ky da quan sat
    if (cycles == 0 || clk_ns == 0) return 0;
    return 1000.0 * bytes / (cycles * clk_ns);
  endfunction
  function real util_pct();   return cycles ? 100.0 * busy  / cycles : 0;  endfunction
  function real stall_pct();  return cycles ? 100.0 * stall / cycles : 0;  endfunction
  function real wr_lat_avg(); return wr_count ? 1.0 * wr_lat_sum / wr_count : 0;  endfunction
  function real rd_lat_avg(); return rd_count ? 1.0 * rd_lat_sum / rd_count : 0;  endfunction
  function real peak_win_mbps();
    longint unsigned m = 0;
    foreach (win_bytes[i]) if (win_bytes[i] > m) m = win_bytes[i];
    return (window && clk_ns) ? 1000.0 * m / (window * clk_ns) : 0;
  endfunction
  function real low_win_mbps();   // cua so thap nhat co truyen du lieu
    longint unsigned m = '1;
    foreach (win_bytes[i]) if (win_bytes[i] != 0 && win_bytes[i] < m) m = win_bytes[i];
    return (m == '1 || !window || !clk_ns) ? 0 : 1000.0 * m / (window * clk_ns);
  endfunction

  function string hist_str(bit wr);
    string s = "";
    for (int k = 0; k < 8; k++) s = {s, $sformatf("%s%0d", k ? "/" : "", wr ? wr_hist[k] : rd_hist[k])};
    return s;
  endfunction

  // bo dem tho, mot dong, monitor in ra khi co +VIP_PERF_RAW
  // (de may doc, dung de so so lieu voi cach do khac)
  function string raw_str();
    return $sformatf("PERF_RAW %s cycles=%0d busy=%0d stall=%0d max_stall_run=%0d wr_bytes=%0d rd_bytes=%0d wr_count=%0d rd_count=%0d wr_lat_sum=%0d rd_lat_sum=%0d wr_lat_min=%0d wr_lat_max=%0d rd_lat_min=%0d rd_lat_max=%0d max_outstanding=%0d",
                     name, cycles, busy, stall, max_stall_run, wr_bytes, rd_bytes, wr_count, rd_count,
                     wr_lat_sum, rd_lat_sum, wr_count ? wr_lat_min : 0, wr_lat_max,
                     rd_count ? rd_lat_min : 0, rd_lat_max, max_outstanding);
  endfunction

  // tom tat mot dong (cung dinh dang trong ca ba VIP)
  function string summary();
    return $sformatf("%s: %0d cycles, util %.1f%%, stall %.1f%% (longest %0d), WR %0d B %.1f MB/s lat %.1f/%0d, RD %0d B %.1f MB/s lat %.1f/%0d, outstanding %0d, peak window %.1f MB/s",
                     name, cycles, util_pct(), stall_pct(), max_stall_run,
                     wr_bytes, mbps(wr_bytes), wr_lat_avg(), wr_lat_max,
                     rd_bytes, mbps(rd_bytes), rd_lat_avg(), rd_lat_max, max_outstanding, peak_win_mbps());
  endfunction
endclass : vip_perf_stats
