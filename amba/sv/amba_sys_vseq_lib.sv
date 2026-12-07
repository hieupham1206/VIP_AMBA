// Cac virtual sequence cua amba_sys_env.

`ifndef AMBA_SYS_VSEQ_LIB_SV
`define AMBA_SYS_VSEQ_LIB_SV

class amba_sys_base_vseq extends uvm_sequence;
  `uvm_object_utils(amba_sys_base_vseq)
  `uvm_declare_p_sequencer(amba_sys_vsqr)

  amba_sys_cfg cfg;

  function new(string name = "amba_sys_base_vseq");
    super.new(name);
  endfunction

  virtual task pre_body();
    cfg = p_sequencer.cfg;
  endtask

  function bit has_sequencer(int unsigned m);
    case (cfg.ports[m].proto)
      AMBA_AXI: return p_sequencer.axi_sqr[m] != null;
      AMBA_AHB: return p_sequencer.ahb_sqr[m] != null;
      default:  return p_sequencer.apb_sqr[m] != null;
    endcase
  endfunction

  // Cac cua so dia chi cua master m: moi vung du lieu ma no toi duoc la mot cua so.
  // Cua so phia slave cua mot vung duoc chia cho moi master toi duoc no
  // (qua bat ky vung nao cua cung port slave), theo thu tu port.
  function void windows(int unsigned m, ref amba_addr_t lo[$], ref amba_addr_t hi[$],
                        ref int unsigned ab[$], ref int unsigned mb[$]);
    lo.delete();  hi.delete();  ab.delete();  mb.delete();
    foreach (cfg.regions[i]) begin
      amba_region  r = cfg.regions[i];
      bit          users[int unsigned];
      int unsigned pos = 0, n = 0;
      amba_addr_t  slice;
      if (!r.allows(m) || !r.check_data || r.slave_err) continue;
      foreach (cfg.regions[j]) begin
        amba_region r2 = cfg.regions[j];
        if (r2.port != r.port || !r2.check_data || r2.slave_err) continue;
        if (r2.slave_base > r.slave_base + (r.hi - r.lo) || r.slave_base > r2.slave_base + (r2.hi - r2.lo)) continue;
        foreach (cfg.ports[k])
          if (cfg.ports[k].role == AMBA_MASTER && r2.allows(k) && has_sequencer(k)) users[k] = 1;
      end
      foreach (users[k]) begin if (k == m) pos = n; n++; end
      slice = ((r.hi - r.lo + 1) / n) & ~amba_addr_t'(63);
      if (slice < 64) continue;
      lo.push_back(r.lo + pos * slice);
      hi.push_back(r.lo + pos * slice + slice - 1);
      ab.push_back(r.access_bytes);
      mb.push_back((r.max_beats != 0 && r.max_beats < cfg.ports[m].max_beats) ? r.max_beats : cfg.ports[m].max_beats);
    end
  endfunction

  // Thao tac
  //   AXI  burst: len + 1 beat, moi beat 2^size byte (INCR / WRAP / FIXED)
  //   AHB  len = 0: transfer don 2^size byte; con lai la burst
  //        (INCR4/8/16, WRAP4/8/16 hoac INCR gom len + 1 beat)
  //   APB  mot transfer (bo qua size va len; strb cho lenh ghi)
  task axi_write(int unsigned m, amba_addr_t a, int unsigned l = 0, int unsigned s = 2,
                 axi_burst_e b = AXI_BURST_INCR);
    axi_master_write_seq w;
    `uvm_do_on_with(w, p_sequencer.axi_sqr[m], { addr == a; len == l; size == s; burst == b; delay inside {[0:3]}; })
  endtask

  // ghi theo pattern: beat k mang d + k * 0x01010101, WSTRB st tren
  // moi beat (0: cac lane dang dung)
  task axi_write_pattern(int unsigned m, amba_addr_t a, int unsigned l, int unsigned s, axi_burst_e b,
                         bit [31:0] d, bit [AXI_MAX_STRB_WIDTH-1:0] st = '0);
    axi_master_write_seq w;
    `uvm_do_on_with(w, p_sequencer.axi_sqr[m], { addr == a; len == l; size == s; burst == b; delay == 0;
                                                  foreach (data[k]) data[k] == d + k * 32'h0101_0101;
                                                  foreach (strb[k]) strb[k] == st; })
  endtask

  task axi_read(int unsigned m, amba_addr_t a, int unsigned l = 0, int unsigned s = 2,
                axi_burst_e b = AXI_BURST_INCR);
    axi_master_read_seq r;
    `uvm_do_on_with(r, p_sequencer.axi_sqr[m], { addr == a; len == l; size == s; burst == b; delay inside {[0:3]}; })
  endtask

  task ahb_write(int unsigned m, amba_addr_t a, int unsigned s = 2, ahb_burst_e b = AHB_SINGLE, int unsigned nb = 1);
    ahb_size_e hs = ahb_size_e'(s);
    if (b == AHB_SINGLE) begin
      ahb_master_single_write_seq w;
      `uvm_do_on_with(w, p_sequencer.ahb_sqr[m], { addr == a; size == hs; delay inside {[0:2]}; })
    end else begin
      ahb_burst_seq w;
      `uvm_do_on_with(w, p_sequencer.ahb_sqr[m], { start_addr == a; burst == b; size == hs;
                                                    direction == AHB_WRITE; num_beats == nb; max_busy <= 1; })
    end
  endtask

  task ahb_read(int unsigned m, amba_addr_t a, int unsigned s = 2, ahb_burst_e b = AHB_SINGLE, int unsigned nb = 1);
    ahb_size_e hs = ahb_size_e'(s);
    if (b == AHB_SINGLE) begin
      ahb_master_single_read_seq r;
      `uvm_do_on_with(r, p_sequencer.ahb_sqr[m], { addr == a; size == hs; delay inside {[0:2]}; })
    end else begin
      ahb_burst_seq r;
      `uvm_do_on_with(r, p_sequencer.ahb_sqr[m], { start_addr == a; burst == b; size == hs;
                                                    direction == AHB_READ; num_beats == nb; max_busy <= 1; })
    end
  endtask

  task apb_write(int unsigned m, amba_addr_t a, bit [APB_MAX_STRB_WIDTH-1:0] st = '1);
    apb_master_single_write_seq w;
    `uvm_do_on_with(w, p_sequencer.apb_sqr[m], { addr == a; strb == st; })
  endtask

  task apb_read(int unsigned m, amba_addr_t a);
    apb_master_single_read_seq r;
    `uvm_do_on_with(r, p_sequencer.apb_sqr[m], { addr == a; })
  endtask

  // Ghi / doc nbytes byte tai a, khong phu thuoc giao thuc (a can theo do rong
  // bus, nbytes la boi so cua no): burst INCR cho AXI, burst INCR hoac transfer
  // don cho AHB, cac transfer APB
  task write_block(int unsigned m, amba_addr_t a, int unsigned nbytes);
    int unsigned bb = cfg.ports[m].data_bytes(), n = nbytes / bb;
    case (cfg.ports[m].proto)
      AMBA_AXI: axi_write(m, a, n - 1, $clog2(bb));
      AMBA_AHB: if (n == 1) ahb_write(m, a, $clog2(bb)); else ahb_write(m, a, $clog2(bb), AHB_INCR, n);
      AMBA_APB: for (int i = 0; i < n; i++) apb_write(m, a + i * bb);
    endcase
  endtask

  task read_block(int unsigned m, amba_addr_t a, int unsigned nbytes);
    int unsigned bb = cfg.ports[m].data_bytes(), n = nbytes / bb;
    case (cfg.ports[m].proto)
      AMBA_AXI: axi_read(m, a, n - 1, $clog2(bb));
      AMBA_AHB: if (n == 1) ahb_read(m, a, $clog2(bb)); else ahb_read(m, a, $clog2(bb), AHB_INCR, n);
      AMBA_APB: for (int i = 0; i < n; i++) apb_read(m, a + i * bb);
    endcase
  endtask
endclass : amba_sys_base_vseq

// Traffic ngau nhien dong thoi tren moi master ACTIVE
class amba_sys_traffic_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_sys_traffic_vseq)

  int unsigned num_trans    = 0;   // moi master; 0: cfg.num_trans (+AMBA_NUM_TRANS)
  int unsigned num_unmapped = 0;   // moi master; 0: cfg.num_unmapped

  function new(string name = "amba_sys_traffic_vseq");
    super.new(name);
  endfunction

  virtual task body();
    int unsigned masters[$];
    if (num_trans == 0)    num_trans    = cfg.num_trans;
    if (num_unmapped == 0) num_unmapped = cfg.num_unmapped;
    void'($value$plusargs("AMBA_NUM_TRANS=%d", num_trans));
    cfg.get_masters(masters);
    foreach (masters[i]) begin
      automatic int unsigned m = masters[i];
      if (!has_sequencer(m)) continue;
      fork run_master(m); join_none
    end
    wait fork;
  endtask

  task run_master(int unsigned m);
    amba_addr_t  lo[$], hi[$], ua;
    int unsigned ab[$], mb[$];
    amba_port_cfg pc = cfg.ports[m];
    int unsigned bb  = pc.data_bytes();
    windows(m, lo, hi, ab, mb);
    if (lo.size() == 0) begin
      `uvm_warning("AMBA_SYS_VSEQ", {pc.name, ": no data region reachable, no traffic"})
      return;
    end
    foreach (lo[w])
      `uvm_info("AMBA_SYS_VSEQ", $sformatf("%s: window 0x%08h-0x%08h", pc.name, lo[w], hi[w]), UVM_LOW)
    begin
      int unsigned ns = (pc.streams > 1) ? pc.streams : 1;
      int unsigned nt = (pc.num_trans >= 0) ? pc.num_trans : num_trans;
      foreach (lo[w]) if ((((hi[w] - lo[w] + 1) / ns) & ~amba_addr_t'(63)) < 64) ns = 1;
      for (int k = 0; k < ns; k++) begin
        automatic int kk = k;
        fork begin
          amba_addr_t slo[$], shi[$];
          foreach (lo[w]) begin
            amba_addr_t sz = ((hi[w] - lo[w] + 1) / ns) & ~amba_addr_t'(63);
            slo.push_back(lo[w] + kk * sz);
            shi.push_back(lo[w] + kk * sz + sz - 1);
          end
          run_stream(m, slo, shi, ab, mb, (nt + ns - 1 - kk) / ns);
        end join_none
      end
      wait fork;
    end
    if (pc.unmapped_err && cfg.find_unmapped(m, ua))
      for (int i = 0; i < num_unmapped; i++) begin
        amba_addr_t a = ua + bb * $urandom_range(0, 15);
        write_block(m, a, bb);
        read_block(m, a, bb);
      end
    `uvm_info("AMBA_SYS_VSEQ", $sformatf("%s: %0d transfers done", pc.name,
              (pc.num_trans >= 0) ? pc.num_trans : num_trans), UVM_LOW)
  endtask

  task run_stream(int unsigned m, amba_addr_t lo[$], amba_addr_t hi[$], int unsigned ab[$], int unsigned mb[$],
                  int unsigned n);
    amba_port_cfg pc = cfg.ports[m];
    for (int t = 0; t < n; t++) begin
      int unsigned w    = $urandom_range(0, lo.size() - 1);
      int unsigned kind = $urandom_range(0, 9);
      case (pc.proto)
        AMBA_AXI: axi_op(m, lo[w], hi[w], kind, ab[w], mb[w]);
        AMBA_AHB: ahb_op(m, lo[w], hi[w], kind, ab[w], mb[w]);
        AMBA_APB: apb_op(m, lo[w], hi[w], kind, ab[w]);
      endcase
    end
  endtask

  // dia chi ngau nhien cua mot block nbytes (can theo 'align') nam trong [lo:hi]
  function amba_addr_t pick(amba_addr_t lo, amba_addr_t hi, int unsigned nbytes, int unsigned align);
    amba_addr_t first = ((lo + align - 1) / align) * align;
    int unsigned n;
    if (first + nbytes - 1 > hi) return first;
    n = (hi - nbytes + 1 - first) / align;
    return first + align * $urandom_range(0, n);
  endfunction

  // kind 0-5: ghi burst INCR + doc lai, 6: ghi narrow + doc lai,
  // 7: ghi burst WRAP + doc lai, 8: ghi FIXED + doc INCR, 9: doc ngau nhien
  // ab != 0: moi truy cap rong ab byte (khong co transfer narrow)
  task axi_op(int unsigned m, amba_addr_t lo, amba_addr_t hi, int unsigned kind, int unsigned ab = 0,
              int unsigned mb = 0);
    int unsigned bb = (ab != 0) ? ab : cfg.ports[m].data_bytes(), sz = $clog2(bb);
    int unsigned maxb = (mb != 0) ? mb : cfg.ports[m].max_beats;
    amba_addr_t  a;
    if (maxb <= 1 && kind inside {[7:8]}) kind = 0;   // Slave AXI4-Lite / slave chi nhan 1 beat
    if (ab != 0 && kind == 6) kind = 0;
    case (kind)
      6: begin
        int unsigned s = $urandom_range(0, sz);
        a = pick(lo, hi, 1 << s, 1 << s);
        axi_write(m, a, 0, s);
        axi_read(m, a, 0, s);
      end
      7: begin
        int unsigned l = (maxb >= 8) ? (2 ** $urandom_range(1, 3)) - 1 : (maxb >= 4 ? 3 : 1);
        amba_addr_t  blk = pick(lo, hi, (l + 1) * bb, (l + 1) * bb);
        a = blk + bb * $urandom_range(0, l);
        axi_write(m, a, l, sz, AXI_BURST_WRAP);
        axi_read(m, blk, l, sz);
      end
      8: begin
        int unsigned l = $urandom_range(1, (maxb < 4) ? maxb - 1 : 3);
        a = pick(lo, hi, bb, bb);
        axi_write(m, a, l, sz, AXI_BURST_FIXED);
        axi_read(m, a, 0, sz);
      end
      9: begin
        int unsigned l = $urandom_range(0, maxb - 1);
        a = pick(lo, hi, (l + 1) * bb, bb);
        axi_read(m, a, l, sz);
      end
      default: begin
        int unsigned l = $urandom_range(0, maxb - 1);
        a = pick(lo, hi, (l + 1) * bb, bb);
        axi_write(m, a, l, sz);
        axi_read(m, a, l, sz);
      end
    endcase
  endtask

  // kind 0-2: word don, 3-4: INCR4/INCR8, 5: INCR khong dinh do dai,
  // 6: WRAP4, 7: narrow don, 8-9: doc ngau nhien; ab giong axi_op
  task ahb_op(int unsigned m, amba_addr_t lo, amba_addr_t hi, int unsigned kind, int unsigned ab = 0,
              int unsigned mb = 0);
    int unsigned bb = (ab != 0) ? ab : cfg.ports[m].data_bytes(), sz = $clog2(bb);
    int unsigned maxb = (mb != 0) ? mb : cfg.ports[m].max_beats;
    amba_addr_t  a;
    ahb_burst_e  b;
    int unsigned n;
    case (kind)
      3:       begin b = AHB_INCR4; n = 4; end
      4:       begin b = AHB_INCR8; n = 8; end
      5:       begin b = AHB_INCR;  n = $urandom_range(2, 6); end
      6:       begin b = AHB_WRAP4; n = 4; end
      default: begin b = AHB_SINGLE; n = 1; end
    endcase
    if (n > maxb) begin b = AHB_SINGLE; n = 1; end
    if (ab != 0 && kind == 7) kind = 0;
    case (kind)
      7: begin
        int unsigned s = $urandom_range(0, sz);
        a = pick(lo, hi, 1 << s, 1 << s);
        ahb_write(m, a, s);
        ahb_read(m, a, s);
      end
      8, 9: begin
        a = pick(lo, hi, bb, bb);
        ahb_read(m, a, sz);
      end
      6: begin
        amba_addr_t blk = pick(lo, hi, n * bb, n * bb);
        a = blk + bb * $urandom_range(0, n - 1);
        ahb_write(m, a, sz, b, n);
        ahb_read(m, blk, sz, (n == 4) ? AHB_INCR4 : AHB_SINGLE, n);   // mot beat neu vung do cho phep
      end
      default: begin
        // block can theo kich thuoc luy thua 2 cua no: khong bao gio vuot bien 1KB
        a = pick(lo, hi, n * bb, 1 << $clog2(n * bb));
        ahb_write(m, a, sz, b, n);
        ahb_read(m, a, sz, b, n);
      end
    endcase
  endtask

  // kind 0-6: ghi + doc lai (PSTRB thua tren APB4 cho kind 5-6, tru khi
  // ab != 0), 7-9: doc ngau nhien
  task apb_op(int unsigned m, amba_addr_t lo, amba_addr_t hi, int unsigned kind, int unsigned ab = 0);
    int unsigned bb = cfg.ports[m].data_bytes();
    amba_addr_t  a  = pick(lo, hi, bb, bb);
    if (kind >= 7) apb_read(m, a);
    else begin
      bit [APB_MAX_STRB_WIDTH-1:0] st = '1;
      if (kind >= 5 && ab == 0 && cfg.ports[m].apb.apb_version == APB4) st = $urandom_range(1, (1 << bb) - 1);
      apb_write(m, a, st);
      apb_read(m, a);
    end
  endtask
endclass : amba_sys_traffic_vseq

`endif // AMBA_SYS_VSEQ_LIB_SV
