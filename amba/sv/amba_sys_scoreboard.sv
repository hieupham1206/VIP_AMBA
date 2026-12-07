// Scoreboard dau-cuoi cua he AMBA, dua tren address map.

`ifndef AMBA_SYS_SCOREBOARD_SV
`define AMBA_SYS_SCOREBOARD_SV

typedef struct {
  logic [7:0]  v;
  bit          err;
  int unsigned port;     // port da thay byte do
  amba_addr_t  a;        // dia chi tren port do
  time         t;
} amba_byte_t;

class amba_byte_q;
  amba_byte_t q[$];
endclass

class amba_sys_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(amba_sys_scoreboard)

  typedef bit [71:0] key_t;   // {port slave, dia chi slave}

  amba_sys_cfg cfg;

  // byte chua ghep duoc: ghi o master, ghi o slave, doc o master, doc o slave
  protected amba_byte_q mw[key_t], sw[key_t], mr[key_t], sr[key_t];
  // du lieu ghi gan nhat cua moi byte phia slave (bo nho tham chieu)
  protected logic [7:0] ref_mem[key_t];
  // transfer cua master dang doi mot time unit
  protected amba_sys_txn  mq[$];
  protected time          mq_t[$];

  int unsigned max_slave_reads = 16;   // lenh doc phia slave chua dung toi, giu theo tung byte

  // thong ke
  int unsigned n_checks, n_errors;
  int unsigned n_wr_match, n_rd_match, n_err_prop, n_decode_err, n_ref_checks;
  int unsigned port_wr[], port_rd[], port_err[];
  int unsigned region_wr[], region_rd[];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (cfg == null && !uvm_config_db#(amba_sys_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "amba_sys_cfg not set")
    port_wr   = new[cfg.ports.size()];  port_rd   = new[cfg.ports.size()];  port_err = new[cfg.ports.size()];
    region_wr = new[cfg.regions.size()]; region_rd = new[cfg.regions.size()];
  endfunction

  // Ham tien ich
  function key_t key(int unsigned p, amba_addr_t a);
    bit [7:0] pb = p;
    return {pb, a};
  endfunction

  function string pname(int unsigned p);  return cfg.ports[p].name;  endfunction

  function void fail(string rule, string msg);
    n_checks++;
    n_errors++;
    `uvm_error(rule, $sformatf("[%s] %s", rule, msg))
  endfunction

  function int region_idx(amba_region r);
    foreach (cfg.regions[i]) if (cfg.regions[i] == r) return i;
    return -1;
  endfunction

  protected function void push(ref amba_byte_q pool[key_t], input key_t k, amba_byte_t b);
    if (!pool.exists(k)) pool[k] = new();
    pool[k].q.push_back(b);
  endfunction

  protected function int find_val(amba_byte_q bq, logic [7:0] v, bit any = 0);
    if (bq == null) return -1;
    foreach (bq.q[i]) if (any || bq.q[i].v === v) return i;
    return -1;
  endfunction

  protected function amba_byte_q get_q(ref amba_byte_q pool[key_t], input key_t k);
    return pool.exists(k) ? pool[k] : null;
  endfunction

  // Diem vao (adapter goi)
  function void observe(amba_sys_txn tx);
    case (cfg.ports[tx.port].role)
      AMBA_MASTER: begin mq.push_back(tx); mq_t.push_back($time); end
      AMBA_SLAVE:  slave_observe(tx);
      default: ;
    endcase
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      amba_sys_txn tx;
      time         t;
      wait (mq.size() > 0);
      t = mq_t[0];
      if ($time < t + 1) #(t + 1 - $time);
      tx = mq.pop_front();
      void'(mq_t.pop_front());
      master_observe(tx);
    end
  endtask

  // Phia master
  function void master_observe(amba_sys_txn tx);
    amba_port_cfg pc = cfg.ports[tx.port];
    int unsigned n_unmapped = 0;
    bit          decode_ok  = 1;
    amba_addr_t  first_bad;
    foreach (tx.addr[j]) begin
      amba_region r = cfg.route(tx.port, tx.addr[j]);
      amba_byte_t b;
      key_t       k;
      if (tx.write) port_wr[tx.port]++; else port_rd[tx.port]++;
      if (tx.err[j]) port_err[tx.port]++;
      if (r == null) begin
        if (n_unmapped == 0) first_bad = tx.addr[j];
        n_unmapped++;
        if (!tx.err[j]) decode_ok = 0;
        continue;
      end
      if (tx.write) region_wr[region_idx(r)]++; else region_rd[region_idx(r)]++;
      b.v = tx.data[j];  b.err = tx.err[j];  b.port = tx.port;  b.a = tx.addr[j];  b.t = $time;
      k = key(r.port, r.to_slave(tx.addr[j]));
      if (tx.write) master_write(k, b, r);
      else          master_read(k, b, r);
    end
    if (n_unmapped > 0 && pc.unmapped_err) begin
      if (!decode_ok)
        fail("SYS_DECODE", $sformatf("%s: %s at 0x%08h is outside its address map but got an OKAY response (%s)",
                                     pc.name, tx.write ? "write" : "read", first_bad, tx.desc));
      else begin
        n_checks++;
        n_decode_err++;
        `uvm_info("AMBA_SYS_SB", $sformatf("%s: unmapped %s at 0x%08h answered with an error", pc.name,
                                           tx.write ? "write" : "read", first_bad), UVM_HIGH)
      end
    end
  endfunction

  function void master_write(key_t k, amba_byte_t m, amba_region r);
    amba_byte_q q = get_q(sw, k);
    int i = find_val(q, m.v);
    if (i >= 0) begin
      amba_byte_t s = q.q[i];
      q.q.delete(i);
      pair_write(m, s, r);
    end else if (q != null && q.q.size() > 0 && !m.err) begin
      amba_byte_t s = q.q.pop_front();
      fail("SYS_WDATA", $sformatf("%s wrote 0x%02h at 0x%08h, %s received 0x%02h at 0x%08h", pname(m.port), m.v, m.a,
                                  pname(s.port), s.v, s.a));
    end else push(mw, k, m);
  endfunction

  function void master_read(key_t k, amba_byte_t m, amba_region r);
    amba_byte_q q = get_q(sr, k);
    int i = find_val(q, m.v, m.err);
    if (i >= 0) begin
      amba_byte_t s = q.q[i];
      for (int d = 0; d <= i; d++) void'(q.q.pop_front());   // cac lenh doc cu hon khong bao gio duoc dung toi
      pair_read(m, s, r);
    end else if (!m.err)
      // Phia slave co the xong muon hon: sau interconnect multi-layer, data
      // phase tren bus slave co the bi HREADY cua master khac keo dai sau khi
      // du lieu da tra ve. Duoc xu ly trong slave_read() hoac luc cuoi test.
      // (Lenh doc ket thuc bang loi thi khong can toi slave: khong co gi de so.)
      push(mr, k, m);
  endfunction

  // Phia slave
  function void slave_observe(amba_sys_txn tx);
    bit route_ok = 1, resp_ok = 1;
    amba_addr_t bad;
    foreach (tx.addr[j]) begin
      amba_region r = cfg.reverse(tx.port, tx.addr[j]);
      amba_byte_t s;
      key_t       k = key(tx.port, tx.addr[j]);
      if (tx.write) port_wr[tx.port]++; else port_rd[tx.port]++;
      if (tx.err[j]) port_err[tx.port]++;
      if (r == null) begin
        if (route_ok) bad = tx.addr[j];
        route_ok = 0;
        continue;
      end
      s.v = tx.data[j];  s.err = tx.err[j];  s.port = tx.port;  s.a = tx.addr[j];  s.t = $time;
      if (r.slave_err && !s.err) resp_ok = 0;
      if (tx.write) slave_write(k, s, r);
      else          slave_read(k, s, r);
    end
    if (!route_ok)
      fail("SYS_ROUTE", $sformatf("%s received an access at 0x%08h that no region maps to this port (%s)",
                                  pname(tx.port), bad, tx.desc));
    if (!resp_ok)
      fail("SYS_SLV_RESP", $sformatf("%s answered OKAY in an error region (%s)", pname(tx.port), tx.desc));
  endfunction

  function void slave_write(key_t k, amba_byte_t s, amba_region r);
    amba_byte_q q = get_q(mw, k);
    int i = find_val(q, s.v);
    if (!s.err) ref_mem[k] = s.v;
    if (i >= 0) begin
      amba_byte_t m = q.q[i];
      q.q.delete(i);
      pair_write(m, s, r);
      return;
    end
    // byte cua master co response OKAY con dang doi o day thi phai co gia tri nay
    if (q != null)
      foreach (q.q[j])
        if (!q.q[j].err) begin
          amba_byte_t m = q.q[j];
          q.q.delete(j);
          fail("SYS_WDATA", $sformatf("%s wrote 0x%02h at 0x%08h, %s received 0x%02h at 0x%08h", pname(m.port), m.v,
                                      m.a, pname(s.port), s.v, s.a));
          return;
        end
    push(sw, k, s);
  endfunction

  function void slave_read(key_t k, amba_byte_t s, amba_region r);
    amba_byte_q q = get_q(mr, k);
    if (!s.err && r.check_data && ref_mem.exists(k)) begin
      n_checks++;
      n_ref_checks++;
      if (s.v !== ref_mem[k])
        fail("SYS_SLV_RDATA", $sformatf("%s returned 0x%02h at 0x%08h, the last data written there is 0x%02h",
                                        pname(s.port), s.v, s.a, ref_mem[k]));
    end
    // da co lenh doc cua master gui ra cho byte nay
    if (q != null && q.q.size() > 0) begin
      int i = find_val(q, s.v);
      amba_byte_t m = q.q[(i >= 0) ? i : 0];
      q.q.delete((i >= 0) ? i : 0);
      if (i >= 0) pair_read(m, s, r);
      else fail("SYS_RDATA", $sformatf("%s read 0x%02h at 0x%08h, %s returned 0x%02h at 0x%08h", pname(m.port), m.v,
                                        m.a, pname(s.port), s.v, s.a));
      if (i >= 0) return;
    end
    push(sr, k, s);
    if (sr[k].q.size() > max_slave_reads) void'(sr[k].q.pop_front());
  endfunction

  // Cac cap da khop
  function void pair_write(amba_byte_t m, amba_byte_t s, amba_region r);
    n_checks++;
    n_wr_match++;
    if (s.err && !m.err)
      fail("SYS_ERR_LOST", $sformatf("%s answered the write at 0x%08h with an error, %s got OKAY (byte 0x%08h)",
                                     pname(s.port), s.a, pname(m.port), m.a));
    else if (s.err) n_err_prop++;
  endfunction

  function void pair_read(amba_byte_t m, amba_byte_t s, amba_region r);
    n_checks++;
    n_rd_match++;
    if (s.err && !m.err)
      fail("SYS_ERR_LOST", $sformatf("%s answered the read at 0x%08h with an error, %s got OKAY (byte 0x%08h)",
                                     pname(s.port), s.a, pname(m.port), m.a));
    else if (s.err) n_err_prop++;
  endfunction

  // Cuoi test
  virtual function void check_phase(uvm_phase phase);
    int unsigned n_lost = 0, n_spur = 0, n_rd = 0;
    super.check_phase(phase);
    while (mq.size() > 0) begin void'(mq_t.pop_front()); master_observe(mq.pop_front()); end
    foreach (mw[k])
      foreach (mw[k].q[i])
        if (!mw[k].q[i].err) begin
          amba_byte_t m = mw[k].q[i];
          if (n_lost++ < cfg.max_report)
            fail("SYS_WR_LOST", $sformatf("%s wrote 0x%02h at 0x%08h (OKAY), %s never received it", pname(m.port),
                                          m.v, m.a, pname(k[71:64])));
          else begin n_errors++; n_checks++; end
        end
    foreach (sw[k])
      foreach (sw[k].q[i]) begin
        amba_byte_t s = sw[k].q[i];
        if (n_spur++ < cfg.max_report)
          fail("SYS_WR_SPURIOUS", $sformatf("%s received a write of 0x%02h at 0x%08h that no master issued",
                                            pname(s.port), s.v, s.a));
        else begin n_errors++; n_checks++; end
      end
    foreach (mr[k])
      foreach (mr[k].q[i]) begin
        amba_byte_t m = mr[k].q[i];
        bit         seen = sr.exists(k) && sr[k].q.size() > 0;
        if (n_rd++ < cfg.max_report) begin
          if (seen)
            fail("SYS_RDATA", $sformatf("%s read 0x%02h at 0x%08h, %s returned 0x%02h for that byte", pname(m.port),
                                        m.v, m.a, pname(k[71:64]), sr[k].q[sr[k].q.size() - 1].v));
          else
            fail("SYS_RD_UNSEEN", $sformatf("%s read 0x%02h at 0x%08h (OKAY), %s returned no data for that byte",
                                            pname(m.port), m.v, m.a, pname(k[71:64])));
        end else begin n_errors++; n_checks++; end
      end
    if (n_lost > cfg.max_report || n_spur > cfg.max_report || n_rd > cfg.max_report)
      `uvm_info("AMBA_SYS_SB", $sformatf("%0d lost and %0d spurious write bytes, %0d unmatched read bytes in total (first %0d of each listed)",
                                        n_lost, n_spur, n_rd, cfg.max_report), UVM_NONE)
    if (n_wr_match + n_rd_match == 0)
      fail("SYS_NO_TRAFFIC", "no master byte was matched with a slave byte - nothing was checked");
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("AMBA_SYS_SB", "------------------------------------------------------------------", UVM_NONE)
    `uvm_info("AMBA_SYS_SB", "                AMBA SYSTEM SCOREBOARD (address map)", UVM_NONE)
    `uvm_info("AMBA_SYS_SB", "------------------------------------------------------------------", UVM_NONE)
    `uvm_info("AMBA_SYS_SB", " port        proto role     bytes written  bytes read  error bytes", UVM_NONE)
    foreach (cfg.ports[p])
      if (cfg.ports[p].role != AMBA_MONITOR)
        `uvm_info("AMBA_SYS_SB", $sformatf(" %-11s %-5s %-8s %13d %11d %12d", cfg.ports[p].name,
                  cfg.ports[p].proto == AMBA_AXI ? "AXI" : cfg.ports[p].proto == AMBA_AHB ? "AHB" : "APB",
                  cfg.ports[p].role.name().substr(5, cfg.ports[p].role.name().len() - 1),
                  port_wr[p], port_rd[p], port_err[p]), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", " region         master bytes written  master bytes read", UVM_NONE)
    foreach (cfg.regions[r])
      `uvm_info("AMBA_SYS_SB", $sformatf(" %-14s %20d %18d", cfg.regions[r].name, region_wr[r], region_rd[r]), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" write bytes matched master->slave : %0d", n_wr_match), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" read bytes matched slave->master  : %0d", n_rd_match), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" slave reads checked against memory: %0d", n_ref_checks), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" error responses propagated        : %0d bytes", n_err_prop), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" unmapped accesses answered error  : %0d", n_decode_err), UVM_NONE)
    `uvm_info("AMBA_SYS_SB", $sformatf(" checks / errors                   : %0d / %0d", n_checks, n_errors), UVM_NONE)
    if (n_errors == 0)
      `uvm_info("AMBA_SYS_SB", " AMBA SYSTEM CHECK PASSED", UVM_NONE)
    else
      `uvm_error("AMBA_SYS_SB", $sformatf(" AMBA SYSTEM CHECK FAILED: %0d errors", n_errors))
    `uvm_info("AMBA_SYS_SB", "------------------------------------------------------------------", UVM_NONE)
  endfunction

endclass : amba_sys_scoreboard

`endif // AMBA_SYS_SCOREBOARD_SV
