`ifndef AHB_SCOREBOARD_SV
`define AHB_SCOREBOARD_SV

`uvm_analysis_imp_decl(_master)
`uvm_analysis_imp_decl(_slave)

// Scoreboard AHB
//   - Mo hinh tham chieu: bo nho theo byte, cap nhat tu cac lenh ghi
//     da xong o phia master (HSIZE bat ky, byte lane lay tu dia chi),
//     du lieu doc duoc so voi no.
//   - Kiem tra response: bao ERROR khi expect_okay_resp=1.
//   - Doi chieu master/slave: transfer ma monitor master va monitor
//     slave thay duoc ghep cap theo noi dung (chieu/dia chi/size),
//     khong phu thuoc thu tu cac monitor gui ra.

class ahb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(ahb_scoreboard)

  uvm_analysis_imp_master #(ahb_seq_item, ahb_scoreboard) master_export;
  uvm_analysis_imp_slave  #(ahb_seq_item, ahb_scoreboard) slave_export;

  // Mo hinh bo nho tham chieu (theo byte)
  bit [7:0] ref_mem [longint];
  bit       unknown_mem [longint];   // cac byte khong xac dinh sau lenh ghi bi loi

  // Chinh sach (ahb_env dat tu ahb_env_cfg)
  bit expect_okay_resp = 1;          // response ERROR duoc bao la loi

  // Thong ke
  int unsigned write_count;
  int unsigned read_count;
  int unsigned match_count;
  int unsigned mismatch_count;
  int unsigned error_resp_count;
  int unsigned pair_ok;
  int unsigned pair_err;
  int unsigned bus_bytes = 4;    // data_width / 8 cua bus that (ahb_env dat)

  // Hang doi ghep cap master/slave
  ahb_seq_item m_pend[$];
  ahb_seq_item s_pend[$];

  function new(string name = "ahb_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    master_export = new("master_export", this);
    slave_export  = new("slave_export", this);
  endfunction

  virtual function void write_slave(ahb_seq_item t);
    if (t.trans inside {AHB_NONSEQ, AHB_SEQ}) pair(t, 0);
  endfunction

  virtual function void write_master(ahb_seq_item t);
    if (t.trans inside {AHB_NONSEQ, AHB_SEQ}) begin
      if (t.resp == AHB_OKAY) begin
        if (t.direction == AHB_WRITE) begin
          store_write(t);
        end else begin
          check_read(t);
        end
      end else begin
        error_resp_count++;
        if (expect_okay_resp)
          `uvm_error("AHB_SCB_RESP", $sformatf("Unexpected ERROR response on %s at Addr=0x%08h",
                     t.direction == AHB_WRITE ? "WRITE" : "READ", t.addr))
        else
          `uvm_info("SCB_ERR_RESP", $sformatf("ERROR response at Addr=0x%08h (not checking data)", t.addr), UVM_MEDIUM)
        if (t.direction == AHB_WRITE) mark_unknown(t);
      end
      pair(t, 1);
    end
  endfunction

  // Luu du lieu ghi vao bo nho tham chieu (tung byte)
  virtual function void store_write(ahb_seq_item t);
    int num_bytes = get_num_bytes(t.size);
    bit [AHB_MAX_ADDR_WIDTH-1:0] aligned_addr = (t.addr / num_bytes) * num_bytes;
    int lane_offset = (bus_bytes > 0) ? (aligned_addr % bus_bytes) : 0;

    for (int i = 0; i < num_bytes; i++) begin
      ref_mem[aligned_addr + i] = t.wdata[(lane_offset + i)*8 +: 8];
      if (unknown_mem.exists(aligned_addr + i)) unknown_mem.delete(aligned_addr + i);
    end

    write_count++;
    `uvm_info("SCB_WR", $sformatf("WRITE Addr=0x%08h Size=%0dB Data=0x%08h",
              aligned_addr, num_bytes, t.wdata), UVM_HIGH)
  endfunction

  virtual function void mark_unknown(ahb_seq_item t);
    int num_bytes = get_num_bytes(t.size);
    bit [AHB_MAX_ADDR_WIDTH-1:0] aligned_addr = (t.addr / num_bytes) * num_bytes;
    for (int i = 0; i < num_bytes; i++) unknown_mem[aligned_addr + i] = 1;
  endfunction

  // So du lieu doc voi bo nho tham chieu
  virtual function void check_read(ahb_seq_item t);
    int num_bytes = get_num_bytes(t.size);
    bit [AHB_MAX_ADDR_WIDTH-1:0] aligned_addr = (t.addr / num_bytes) * num_bytes;
    int lane_offset = (bus_bytes > 0) ? (aligned_addr % bus_bytes) : 0;
    bit [AHB_MAX_DATA_WIDTH-1:0] expected_data = '0;
    bit [AHB_MAX_DATA_WIDTH-1:0] mask = '0;

    // Chi so cac byte co gia tri tham chieu xac dinh (byte chua ghi bao gio
    // thi trong bo nho RTL la khong xac dinh, byte sau lenh ghi ERROR cung vay)
    for (int i = 0; i < num_bytes; i++) begin
      if (ref_mem.exists(aligned_addr + i) && !unknown_mem.exists(aligned_addr + i)) begin
        expected_data[(lane_offset + i)*8 +: 8] = ref_mem[aligned_addr + i];
        mask[(lane_offset + i)*8 +: 8] = 8'hFF;
      end
    end

    read_count++;
    if (mask == '0) begin
      `uvm_info("SCB_SKIP", $sformatf("Read of unwritten Addr=0x%08h - not checked", aligned_addr), UVM_HIGH)
      return;
    end

    // Mask de chi so cac byte dang dung
    if ((t.rdata & mask) !== (expected_data & mask)) begin
      mismatch_count++;
      `uvm_error("SCB_DATA_MISMATCH", $sformatf(
        "Read Mismatch at Addr=0x%08h Size=%0dB: Expected=0x%08h, Actual=0x%08h",
        aligned_addr, num_bytes, expected_data & mask, t.rdata & mask))
    end else begin
      match_count++;
      `uvm_info("SCB_DATA_MATCH", $sformatf(
        "Read Match at Addr=0x%08h Size=%0dB: Data=0x%08h",
        aligned_addr, num_bytes, t.rdata & mask), UVM_HIGH)
    end
  endfunction

  // Lay so byte tu ma HSIZE
  virtual function int get_num_bytes(ahb_size_e size);
    case (size)
      AHB_SIZE_8:    return 1;
      AHB_SIZE_16:   return 2;
      AHB_SIZE_32:   return 4;
      AHB_SIZE_64:   return 8;
      AHB_SIZE_128:  return 16;
      AHB_SIZE_256:  return 32;
      AHB_SIZE_512:  return 64;
      AHB_SIZE_1024: return 128;
      default:       return 4;
    endcase
  endfunction

  // Ghep cap master/slave (khong phu thuoc thu tu)
  function bit same_key(ahb_seq_item a, ahb_seq_item b);
    return a.direction == b.direction && a.addr == b.addr && a.size == b.size;
  endfunction

  function void pair(ahb_seq_item t, bit from_master);
    int idx = -1;
    if (t.aborted) return;   // bi reset cat ngang: khong phai transfer tron ven o ca hai phia
    if (from_master) begin
      foreach (s_pend[i]) if (same_key(t, s_pend[i])) begin idx = i; break; end
      if (idx < 0) begin m_pend.push_back(t); return; end
      compare_pair(t, s_pend[idx]);
      s_pend.delete(idx);
    end else begin
      foreach (m_pend[i]) if (same_key(t, m_pend[i])) begin idx = i; break; end
      if (idx < 0) begin s_pend.push_back(t); return; end
      compare_pair(m_pend[idx], t);
      m_pend.delete(idx);
    end
  endfunction

  function void compare_pair(ahb_seq_item m, ahb_seq_item s);
    string why = "";
    int num_bytes = get_num_bytes(m.size);
    int lane_offset = (bus_bytes > 0) ? (((m.addr / num_bytes) * num_bytes) % bus_bytes) : 0;
    bit [AHB_MAX_DATA_WIDTH-1:0] dm = '0;
    for (int i = 0; i < num_bytes; i++) dm[(lane_offset + i)*8 +: 8] = 8'hFF;
    if (m.resp != s.resp)
      why = $sformatf("resp %s vs %s", m.resp.name(), s.resp.name());
    else if (m.direction == AHB_WRITE && (m.wdata & dm) !== (s.wdata & dm))
      why = $sformatf("HWDATA 0x%08h vs 0x%08h", m.wdata & dm, s.wdata & dm);
    else if (m.direction == AHB_READ && m.resp == AHB_OKAY && (m.rdata & dm) !== (s.rdata & dm))
      why = $sformatf("HRDATA 0x%08h vs 0x%08h", m.rdata & dm, s.rdata & dm);
    else if (m.prot != s.prot)
      why = $sformatf("HPROT 0x%0h vs 0x%0h", m.prot, s.prot);
    else if (m.lock != s.lock)
      why = $sformatf("HMASTLOCK %0d vs %0d", m.lock, s.lock);

    if (why == "") pair_ok++;
    else begin
      pair_err++;
      `uvm_error("AHB_SCB_PAIR", $sformatf("Master/Slave view mismatch for %s addr=0x%08h: %s",
                 m.direction.name(), m.addr, why))
    end
  endfunction

  // Kiem tra cuoi test
  virtual function void check_phase(uvm_phase phase);
    int unsigned m_left = 0;
    super.check_phase(phase);
    // Phan con du chi co nghia khi ca hai phia deu dua vao scoreboard. Transfer cua master
    // bi default slave cua decoder tra ERROR thi khong bao gio toi slave.
    foreach (m_pend[i]) if (m_pend[i].resp == AHB_OKAY) m_left++;
    if (m_left > 0 && (s_pend.size() > 0 || pair_ok + pair_err > 0))
      `uvm_error("AHB_SCB_PAIR", $sformatf("%0d master-side transfer(s) never observed by a slave monitor", m_left))
    if (s_pend.size() > 0 && (m_pend.size() > 0 || pair_ok + pair_err > 0))
      `uvm_error("AHB_SCB_PAIR", $sformatf("%0d slave-side transfer(s) never observed by the master monitor", s_pend.size()))
    // Test ma monitor khong dua ra gi thi chua kiem tra gi ca (sai vif, chua noi monitor)
    if (write_count + read_count + error_resp_count == 0)
      `uvm_error("SCB_NO_TRAFFIC", "No AHB transfer reached the scoreboard - nothing was checked")
  endfunction

  // Report phase: tong ket thong ke
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), "\n", UVM_LOW)
    `uvm_info(get_type_name(), "╔══════════════════════════════════════════════════╗", UVM_LOW)
    `uvm_info(get_type_name(), "║          AHB SCOREBOARD SUMMARY                 ║", UVM_LOW)
    `uvm_info(get_type_name(), "╠══════════════════════════════════════════════════╣", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Writes:     %0d", write_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Reads:      %0d", read_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Matches:    %0d", match_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Mismatches: %0d", mismatch_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Error Resp: %0d", error_resp_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Pairs OK:   %0d", pair_ok), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("║  Pair Errors:%0d", pair_err), UVM_LOW)
    `uvm_info(get_type_name(), "╚══════════════════════════════════════════════════╝", UVM_LOW)

    if (mismatch_count > 0)
      `uvm_error(get_type_name(), $sformatf("SCOREBOARD FAILED: %0d data mismatches detected!", mismatch_count))
    else if (read_count > 0)
      `uvm_info(get_type_name(), "SCOREBOARD PASSED: All reads matched expected data.", UVM_LOW)
  endfunction

endclass : ahb_scoreboard

`endif // AHB_SCOREBOARD_SV
