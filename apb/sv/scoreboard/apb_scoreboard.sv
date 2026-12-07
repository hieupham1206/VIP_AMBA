// Scoreboard APB.

`ifndef APB_SCOREBOARD_SV
`define APB_SCOREBOARD_SV

`uvm_analysis_imp_decl(_master)
`uvm_analysis_imp_decl(_slave)

class apb_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(apb_scoreboard)

  // Transaction cua bus dang quan sat (monitor master, hoac monitor slave khi
  // environment khong co agent master)
  uvm_analysis_imp_master #(apb_seq_item, apb_scoreboard) master_export;
  // Transfer ma cac monitor slave thay (ghep cap voi goc nhin cua master)
  uvm_analysis_imp_slave  #(apb_seq_item, apb_scoreboard) slave_export;

  // Thiet lap (apb_env dat tu apb_env_cfg)
  int unsigned bus_bytes        = 4;   // data_width / 8
  bit          expect_okay_resp = 1;   // response PSLVERR duoc bao la loi
  bit          apb3             = 0;   // khong co PSTRB: moi lenh ghi cap nhat tat ca lane

  // Bo nho tham chieu
  bit [7:0] ref_mem[bit [APB_MAX_ADDR_WIDTH-1:0]];
  bit       unknown_mem[bit [APB_MAX_ADDR_WIDTH-1:0]]; // cac byte khong xac dinh sau lenh ghi bi loi

  // Bo dem
  int unsigned write_count = 0;
  int unsigned read_count  = 0;
  int unsigned match_count = 0;
  int unsigned mismatch_count = 0;
  int unsigned error_resp_count = 0;
  int unsigned pair_ok = 0;
  int unsigned pair_err = 0;

  // Hang doi ghep cap master/slave
  apb_seq_item m_pend[$];
  apb_seq_item s_pend[$];

  // Constructor
  function new(string name = "apb_scoreboard", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    master_export = new("master_export", this);
    slave_export  = new("slave_export", this);
  endfunction

  virtual function void write_master(apb_seq_item item);
    process_transaction(item);
    pair(item, 1);
  endfunction

  virtual function void write_slave(apb_seq_item item);
    pair(item, 0);
  endfunction

  // Xu ly mot transaction
  virtual function void process_transaction(apb_seq_item item);
    // Theo doi response loi
    if (item.resp == APB_SLVERR) begin
      error_resp_count++;
      if (expect_okay_resp)
        `uvm_error("APB_SCB_RESP", $sformatf("Unexpected PSLVERR on %s at addr=0x%08h",
                   item.direction == APB_WRITE ? "WRITE" : "READ", item.addr))
      else
        `uvm_info(get_type_name(), $sformatf("SLVERR response at addr=0x%08h", item.addr), UVM_MEDIUM)
      // Lenh ghi bi loi thi cac byte dich o trang thai khong xac dinh
      if (item.direction == APB_WRITE) mark_unknown(item);
      return;
    end

    if (item.direction == APB_WRITE) begin
      // Luu du lieu ghi vao bo nho tham chieu
      write_to_ref_mem(item);
      write_count++;
      `uvm_info(get_type_name(), $sformatf("Write stored: addr=0x%08h data=0x%08h strb=0x%01h",
                item.addr, item.data, item.strb), UVM_HIGH)
    end else begin
      // So du lieu doc voi bo nho tham chieu
      read_count++;
      check_read_data(item);
    end
  endfunction

  // Ghi vao bo nho tham chieu (theo byte, co strobe)
  // Byte lane chon theo dia chi word can theo bus
  function bit [APB_MAX_ADDR_WIDTH-1:0] word_base(bit [APB_MAX_ADDR_WIDTH-1:0] a);
    return (a / bus_bytes) * bus_bytes;
  endfunction

  virtual function void write_to_ref_mem(apb_seq_item item);
    bit [APB_MAX_ADDR_WIDTH-1:0] base = word_base(item.addr);
    for (int i = 0; i < bus_bytes; i++) begin
      if (item.strb[i] || apb3) begin
        ref_mem[base + i] = item.data[i*8 +: 8];
        if (unknown_mem.exists(base + i)) unknown_mem.delete(base + i);
      end
    end
  endfunction

  virtual function void mark_unknown(apb_seq_item item);
    bit [APB_MAX_ADDR_WIDTH-1:0] base = word_base(item.addr);
    for (int i = 0; i < bus_bytes; i++)
      if (item.strb[i] || apb3) unknown_mem[base + i] = 1;
  endfunction

  // Kiem tra du lieu doc voi tham chieu
  virtual function void check_read_data(apb_seq_item item);
    bit [APB_MAX_DATA_WIDTH-1:0] expected_data = '0;
    bit [APB_MAX_DATA_WIDTH-1:0] mask = '0;
    bit addr_exists = 0;
    bit [APB_MAX_ADDR_WIDTH-1:0] base = word_base(item.addr);

    // Dung du lieu mong doi tu bo nho tham chieu (chi so cac byte da biet)
    for (int i = 0; i < bus_bytes; i++) begin
      if (ref_mem.exists(base + i) && !unknown_mem.exists(base + i)) begin
        expected_data[i*8 +: 8] = ref_mem[base + i];
        mask[i*8 +: 8] = 8'hFF;
        addr_exists = 1;
      end
    end

    if (!addr_exists) begin
      `uvm_info(get_type_name(),
                $sformatf("Read from uninitialized address 0x%08h, skipping check", item.addr),
                UVM_MEDIUM)
      return;
    end

    if ((item.rdata & mask) === (expected_data & mask)) begin
      match_count++;
      `uvm_info(get_type_name(),
                $sformatf("MATCH: addr=0x%08h data=0x%08h", item.addr, item.rdata), UVM_HIGH)
    end else begin
      mismatch_count++;
      `uvm_error(get_type_name(),
                 $sformatf("MISMATCH: addr=0x%08h expected=0x%08h actual=0x%08h",
                           item.addr, expected_data, item.rdata))
    end
  endfunction

  // Ghep cap master/slave (khong phu thuoc thu tu)
  function bit same_key(apb_seq_item a, apb_seq_item b);
    return a.direction == b.direction && a.addr == b.addr;
  endfunction

  function void pair(apb_seq_item item, bit from_master);
    int idx = -1;
    if (item.aborted) return;   // bi reset cat ngang: khong phai transfer tron ven o ca hai phia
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

  function void compare_pair(apb_seq_item m, apb_seq_item s);
    string why = "";
    bit [APB_MAX_DATA_WIDTH-1:0] dm = '0;
    for (int i = 0; i < bus_bytes; i++)
      if (m.direction == APB_READ || m.strb[i] || apb3) dm[i*8 +: 8] = 8'hFF;
    if (m.resp != s.resp)
      why = $sformatf("resp %s vs %s", m.resp.name(), s.resp.name());
    else if (m.direction == APB_WRITE && !apb3 && m.strb != s.strb)
      why = $sformatf("PSTRB 0x%0h vs 0x%0h", m.strb, s.strb);
    else if (m.direction == APB_WRITE && (m.data & dm) !== (s.data & dm))
      why = $sformatf("PWDATA 0x%08h vs 0x%08h", m.data & dm, s.data & dm);
    else if (m.direction == APB_READ && m.resp == APB_OKAY && (m.rdata & dm) !== (s.rdata & dm))
      why = $sformatf("PRDATA 0x%08h vs 0x%08h", m.rdata & dm, s.rdata & dm);
    else if (!apb3 && m.prot != s.prot)   // APB3 khong co PPROT
      why = $sformatf("PPROT %0d vs %0d", m.prot, s.prot);

    if (why == "") pair_ok++;
    else begin
      pair_err++;
      `uvm_error("APB_SCB_PAIR", $sformatf("Master/Slave view mismatch for %s addr=0x%08h: %s",
                 m.direction.name(), m.addr, why))
    end
  endfunction

  // Kiem tra cuoi test
  virtual function void check_phase(uvm_phase phase);
    int unsigned m_left = 0;
    super.check_phase(phase);
    // Phan con du chi co nghia khi ca hai phia deu dua vao scoreboard. Transfer cua master
    // bi interconnect tra PSLVERR (decode error) thi khong bao gio toi slave.
    foreach (m_pend[i]) if (m_pend[i].resp == APB_OKAY) m_left++;
    if (m_left > 0 && (s_pend.size() > 0 || pair_ok + pair_err > 0))
      `uvm_error("APB_SCB_PAIR", $sformatf("%0d master-side transfer(s) never observed by a slave monitor", m_left))
    if (s_pend.size() > 0 && (m_pend.size() > 0 || pair_ok + pair_err > 0))
      `uvm_error("APB_SCB_PAIR", $sformatf("%0d slave-side transfer(s) never observed by the master monitor", s_pend.size()))
    // Test ma monitor khong dua ra gi thi chua kiem tra gi ca (sai vif, chua noi monitor)
    if (write_count + read_count + error_resp_count == 0)
      `uvm_error("SCB_NO_TRAFFIC", "No APB transfer reached the scoreboard - nothing was checked")
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), "=== Scoreboard Summary ===", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Writes:     %0d", write_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Reads:      %0d", read_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Matches:    %0d", match_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Mismatches: %0d", mismatch_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  SLVERR:     %0d", error_resp_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Pairs ok:   %0d", pair_ok), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Pair errors:%0d", pair_err), UVM_LOW)

    if (mismatch_count > 0)
      `uvm_error(get_type_name(), $sformatf("SCOREBOARD FAILED: %0d mismatches", mismatch_count))
    else
      `uvm_info(get_type_name(), "SCOREBOARD PASSED", UVM_LOW)
  endfunction

endclass : apb_scoreboard

`endif // APB_SCOREBOARD_SV
