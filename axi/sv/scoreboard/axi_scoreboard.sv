`ifndef AXI_SCOREBOARD_SV
`define AXI_SCOREBOARD_SV

`uvm_analysis_imp_decl(_master)
`uvm_analysis_imp_decl(_slave)

// Scoreboard AXI (cac method deu virtual: scoreboard con cai bang factory
// override co the thay mo hinh tham chieu, vi du cho ngoai vi
// co thanh ghi khong hanh xu nhu bo nho)
//  - Mo hinh tham chieu: shadow memory theo byte, cap nhat tu cac lenh
//    ghi da xong o phia master (theo WSTRB, loai burst, transfer narrow
//    va khong can, va ngu nghia exclusive access).
//  - Kiem tra doc: moi beat cua moi lenh doc phia master duoc so voi
//    shadow memory tren dung cac byte lane ma beat do mang tren bus.
//  - Kiem tra response: bao SLVERR/DECERR khi expect_okay_resp=1.
//  - Doi chieu master/slave: transaction ma monitor master va monitor
//    slave thay duoc ghep cap theo noi dung (type/addr/len/size/burst),
//    khong phu thuoc thu tu hai monitor gui ra.
class axi_scoreboard extends uvm_scoreboard;

  uvm_analysis_imp_master #(axi_seq_item, axi_scoreboard) master_export;
  uvm_analysis_imp_slave  #(axi_seq_item, axi_scoreboard) slave_export;

  // Cau hinh (axi_env dat tu axi_env_cfg)
  int unsigned bus_bytes        = 4;  // data_width / 8 cua bus that
  bit          expect_okay_resp = 1;  // bao response SLVERR/DECERR la loi

  // Mo hinh tham chieu
  bit [7:0] shadow_mem[bit [AXI_MAX_ADDR_WIDTH-1:0]];
  bit       unknown_mem[bit [AXI_MAX_ADDR_WIDTH-1:0]]; // cac byte co noi dung khong xac dinh (sau lenh ghi loi)

  // Hang doi ghep cap master/slave
  axi_seq_item m_pend[$];
  axi_seq_item s_pend[$];

  // Thong ke
  int unsigned n_writes, n_reads, n_beats_checked;
  int unsigned n_data_err, n_resp_err, n_pair_ok, n_pair_err;
  int unsigned n_decoded;   // DECERR duoc tra loi ngay truoc slave (khong co transaction phia slave)
  int unsigned n_excl_fail;
  int unsigned n_aborted_writes;   // lenh ghi bi reset cat ngang: cac byte cua no thanh khong xac dinh

  `uvm_component_utils(axi_scoreboard)

  function new(string name, uvm_component parent);
    super.new(name, parent);
    master_export = new("master_export", this);
    slave_export = new("slave_export", this);
  endfunction

  // Dau vao analysis
  virtual function void write_master(axi_seq_item item);
    if (item.aborted) begin            // lenh ghi bi reset cat ngang (xem axi_monitor)
      if (item.direction == AXI_WRITE) mark_aborted_write(item);
      return;
    end
    check_response(item);
    if (item.direction == AXI_WRITE) predict_write(item);
    else                              check_read(item);
    pair(item, 1);
  endfunction

  virtual function void write_slave(axi_seq_item item);
    if (item.aborted) return;
    pair(item, 0);
  endfunction

  // Ham tien ich cho byte lane
  function bit [AXI_MAX_ADDR_WIDTH-1:0] bus_base(bit [AXI_MAX_ADDR_WIDTH-1:0] a);
    return (a / bus_bytes) * bus_bytes;
  endfunction

  // Khoang dia chi byte [lo, hi] ma beat i cua transfer mang
  function void beat_range(axi_seq_item item, int i,
                           output bit [AXI_MAX_ADDR_WIDTH-1:0] lo,
                           output bit [AXI_MAX_ADDR_WIDTH-1:0] hi);
    int unsigned nb = (1 << item.size);
    lo = item.get_beat_addr(i);
    hi = (lo / nb) * nb + nb - 1;   // toi het container can theo size
  endfunction

  // Kiem tra response
  virtual function void check_response(axi_seq_item item);
    foreach (item.resp[i]) begin
      if (item.resp[i] == AXI_RESP_SLVERR || item.resp[i] == AXI_RESP_DECERR) begin
        n_resp_err++;
        if (expect_okay_resp)
          `uvm_error("SCB_RESP", $sformatf("Unexpected %s on %s addr=0x%0h id=%0d beat=%0d",
                     item.resp[i].name(), item.direction.name(), item.addr, item.id, i))
        else
          `uvm_info("SCB_RESP", $sformatf("%s on %s addr=0x%0h (error responses allowed)",
                    item.resp[i].name(), item.direction.name(), item.addr), UVM_MEDIUM)
        if (item.direction == AXI_WRITE) break; // moi lenh ghi mot response B
      end
      if (item.resp[i] == AXI_RESP_EXOKAY && item.lock != AXI_LOCK_EXCLUSIVE) begin
        n_resp_err++;
        `uvm_error("SCB_RESP", $sformatf("EXOKAY returned for a non-exclusive %s at addr=0x%0h",
                   item.direction.name(), item.addr))
      end
    end
  endfunction

  // Lenh ghi bi reset cat ngang co the da toi hoac chua toi bo nho:
  // moi byte ma burst cua no tro toi thanh khong xac dinh cho toi khi duoc ghi lai
  virtual function void mark_aborted_write(axi_seq_item item);
    n_aborted_writes++;
    for (int i = 0; i <= item.len; i++) begin
      bit [AXI_MAX_ADDR_WIDTH-1:0] lo, hi;
      beat_range(item, i, lo, hi);
      for (bit [AXI_MAX_ADDR_WIDTH-1:0] a = lo; a <= hi; a++) unknown_mem[a] = 1;
    end
    `uvm_info("SCB", $sformatf("Write to 0x%0h (len %0d) interrupted by a reset: its bytes are now undefined",
              item.addr, item.len), UVM_MEDIUM)
  endfunction

  // Du doan lenh ghi
  virtual function void predict_write(axi_seq_item item);
    axi_resp_e r = (item.resp.size() > 0) ? item.resp[0] : AXI_RESP_OKAY;
    bit committed = 1;
    n_writes++;

    // Lenh ghi exclusive fail (OKAY thay vi EXOKAY) khong duoc cap nhat bo nho
    if (item.lock == AXI_LOCK_EXCLUSIVE && r == AXI_RESP_OKAY) begin
      committed = 0;
      n_excl_fail++;
      `uvm_info("SCB", $sformatf("Exclusive write to 0x%0h failed (OKAY) - memory unchanged", item.addr), UVM_MEDIUM)
    end

    `uvm_info("SCB", $sformatf("Predicting write addr=0x%0h len=%0d burst=%s size=%0d resp=%s",
              item.addr, item.len, item.burst.name(), item.size, r.name()), UVM_HIGH)

    foreach (item.data[i]) begin
      bit [AXI_MAX_ADDR_WIDTH-1:0] lo, hi, base;
      beat_range(item, i, lo, hi);
      base = bus_base(lo);
      for (int j = 0; j < bus_bytes; j++) begin
        if (i < item.strb.size() && item.strb[i][j]) begin
          bit [AXI_MAX_ADDR_WIDTH-1:0] a = base + j;
          if (r == AXI_RESP_SLVERR || r == AXI_RESP_DECERR) begin
            // Slave co the da ghi hoac chua ghi byte nay: noi dung khong xac dinh
            unknown_mem[a] = 1;
          end else if (committed) begin
            shadow_mem[a] = item.data[i][j*8 +: 8];
            if (unknown_mem.exists(a)) unknown_mem.delete(a);
          end
        end
      end
    end
  endfunction

  // Kiem tra doc
  virtual function void check_read(axi_seq_item item);
    bit error_flag = 0;
    n_reads++;

    foreach (item.data[i]) begin
      bit [AXI_MAX_ADDR_WIDTH-1:0] lo, hi, base;
      bit [AXI_MAX_DATA_WIDTH-1:0] exp_data = '0, mask = '0;

      if (i < item.resp.size() &&
          (item.resp[i] == AXI_RESP_SLVERR || item.resp[i] == AXI_RESP_DECERR))
        continue; // du lieu khong hop le o beat loi

      beat_range(item, i, lo, hi);
      base = bus_base(lo);
      for (bit [AXI_MAX_ADDR_WIDTH-1:0] a = lo; a <= hi; a++) begin
        int lane = a - base;
        if (lane >= bus_bytes) break;
        if (shadow_mem.exists(a) && !unknown_mem.exists(a)) begin
          exp_data[lane*8 +: 8] = shadow_mem[a];
          mask[lane*8 +: 8]     = 8'hFF;
        end
      end

      if (mask != '0) begin
        n_beats_checked++;
        if ((item.data[i] & mask) !== (exp_data & mask)) begin
          n_data_err++;
          error_flag = 1;
          `uvm_error("SCB_FAIL", $sformatf("Read mismatch at 0x%0h (beat %0d, %s). Exp: 0x%0h, Act: 0x%0h, mask=0x%0h",
                     lo, i, item.burst.name(), exp_data & mask, item.data[i] & mask, mask))
        end
      end
    end

    if (!error_flag)
      `uvm_info("SCB_PASS", $sformatf("Read OK addr=0x%0h len=%0d (%s)", item.addr, item.len, item.burst.name()), UVM_HIGH)
  endfunction

  // Ghep cap master/slave (khong phu thuoc thu tu)
  virtual function bit same_key(axi_seq_item a, axi_seq_item b);
    return a.direction == b.direction && a.addr == b.addr &&
           a.len == b.len && a.size == b.size && a.burst == b.burst;
  endfunction

  virtual function void pair(axi_seq_item item, bit from_master);
    int idx = -1;
    if (from_master) begin
      foreach (s_pend[i]) if (same_key(item, s_pend[i])) begin idx = i; break; end
      if (idx < 0) begin m_pend.push_back(item); return; end
      compare_pair(item, s_pend[idx]);
      s_pend.delete(idx);
    end else begin
      foreach (m_pend[i]) if (same_key(item, m_pend[i])) begin idx = i; break; end
      if (idx < 0) begin s_pend.push_back(item); return; end
      compare_pair(m_pend[idx], item);
      m_pend.delete(idx);
    end
  endfunction

  virtual function void compare_pair(axi_seq_item m, axi_seq_item s);
    string why = "";
    if (m.data.size() != s.data.size())
      why = $sformatf("beat count %0d vs %0d", m.data.size(), s.data.size());
    else foreach (m.data[i]) begin
      bit [AXI_MAX_DATA_WIDTH-1:0] dm = '1;
      if (m.direction == AXI_WRITE) begin
        dm = '0;
        for (int j = 0; j < bus_bytes; j++) if (m.strb[i][j]) dm[j*8 +: 8] = 8'hFF;
        if (m.strb[i] != s.strb[i]) begin why = $sformatf("WSTRB beat %0d: 0x%0h vs 0x%0h", i, m.strb[i], s.strb[i]); break; end
      end
      if ((m.data[i] & dm) !== (s.data[i] & dm)) begin
        why = $sformatf("data beat %0d: 0x%0h vs 0x%0h", i, m.data[i], s.data[i]); break;
      end
    end
    if (why == "" && m.resp.size() > 0 && s.resp.size() > 0 && m.resp[0] != s.resp[0])
      why = $sformatf("resp %s vs %s", m.resp[0].name(), s.resp[0].name());

    if (why == "") n_pair_ok++;
    else begin
      n_pair_err++;
      `uvm_error("SCB_FAIL", $sformatf("Master/Slave view mismatch for %s addr=0x%0h: %s",
                 m.direction.name(), m.addr, why))
    end
  endfunction

  // Kiem tra cuoi test
  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    // DECERR phia master ma khong co transaction phia slave tuong ung la do
    // decoder truoc slave tra loi (interconnect, MMU): khong phai bi mat
    foreach (m_pend[i])
      if (m_pend[i].resp.size() > 0 && m_pend[i].resp[0] == AXI_RESP_DECERR) n_decoded++;
    m_pend = m_pend.find(t) with (!(t.resp.size() > 0 && t.resp[0] == AXI_RESP_DECERR));
    // Phan con du chi co nghia khi ca hai monitor deu dua vao scoreboard
    if (m_pend.size() > 0 && (s_pend.size() > 0 || n_pair_ok + n_pair_err > 0))
      `uvm_error("SCB_FAIL", $sformatf("%0d master-side transaction(s) never observed by the slave monitor", m_pend.size()))
    if (s_pend.size() > 0 && (m_pend.size() > 0 || n_pair_ok + n_pair_err > 0))
      `uvm_error("SCB_FAIL", $sformatf("%0d slave-side transaction(s) never observed by the master monitor", s_pend.size()))
    // Test ma khong monitor nao dua ra gi thi chua kiem tra gi ca (sai vif, chua noi monitor)
    if (n_writes + n_reads == 0 && s_pend.size() == 0)
      `uvm_error("SCB_NO_TRAFFIC", "No AXI transaction reached the scoreboard - nothing was checked")
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SCB_REPORT", $sformatf(
      "AXI Scoreboard: writes=%0d reads=%0d beats_checked=%0d data_errors=%0d resp_errors=%0d excl_fail=%0d pairs_ok=%0d pair_errors=%0d decerr_before_slave=%0d writes_cut_by_reset=%0d",
      n_writes, n_reads, n_beats_checked, n_data_err, n_resp_err, n_excl_fail, n_pair_ok, n_pair_err, n_decoded, n_aborted_writes), UVM_NONE)
  endfunction

endclass : axi_scoreboard

`endif
