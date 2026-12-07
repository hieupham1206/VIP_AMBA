`ifndef AXI_RANDOM_BURST_SEQ_SV
`define AXI_RANDOM_BURST_SEQ_SV

// Traffic AXI4 constrained-random, khong phu thuoc do rong bus
//   Burst FIXED / INCR / WRAP ngau nhien, size toi do rong bus, do dai,
//   INCR bat dau khong can, du lieu ngau nhien tren moi lane va strobe ngau nhien
//   (axi_seq_item giu strobe trong cac lane dang dung cua moi beat), ID va
//   chieu ngau nhien. Transaction duoc phat lien tiep, khong doi response
//   (dung response handler), nen driver luon co nhieu transaction
//   outstanding. Moi traffic nam trong mot cua so de lenh doc trung vao
//   byte da ghi truoc do; scoreboard kiem tra tung byte nhu vay.
//   AXI khong sap thu tu giua doc va ghi, cung nhu giua cac lenh ghi khac ID,
//   nen transaction nao chong vung voi mot transaction outstanding (mot trong
//   hai la lenh ghi) phai doi cai kia xong - giong master that phai lam.
class axi_random_burst_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_random_burst_seq)

  rand int unsigned num_txn;
  rand bit [31:0]   base;                  // dia chi goc cua cua so (can 4KB)
  rand int unsigned window;                // kich thuoc cua so tinh bang byte (<= 4KB)
  rand int unsigned max_len;               // burst INCR dai nhat - 1
  rand int unsigned write_pct;
  rand int unsigned num_ids;
  rand bit          random_attr;           // AxQOS / AxREGION / AxPROT / AxCACHE ngau nhien (ma hop le)
  rand bit          wrap_en;               // cho phep burst WRAP
  rand bit          fixed_en;              // cho phep burst FIXED
  int unsigned      data_bytes = 4;        // do rong bus tinh bang byte (lay tu agent)
  bit [31:0]        bases[$];              // nhieu cua so (can 4KB, moi cai rong bang window):
                                           // moi transaction chon mot cai; rong = chi dung base
  bit               narrow_en = 1;         // 0: moi transfer dung ca do rong bus
  bit               full_strb = 0;         // 1: moi beat mang ca word cua bus (full size,
                                           // dia chi can theo bus, bat het strobe)

  constraint c_defaults {
    soft num_txn == 100;  soft base == 32'h0001_0000;  base[11:0] == 0;
    soft window == 1024;  window inside {[64:4096]};
    soft max_len == 15;  max_len <= 255;  soft write_pct == 50;  write_pct <= 100;
    soft num_ids == 8;  num_ids inside {[1:16]};  soft random_attr == 0;
    soft wrap_en == 1;  soft fixed_en == 1;
  }

  int unsigned  n_sent, n_rsp, n_wr, n_rd, n_hazard_waits;
  int unsigned  n_by_burst[axi_burst_e];

  // cac transaction outstanding va khoang byte ma chung cham toi
  axi_seq_item  pend[$];
  event         pend_changed;

  function new(string name = "axi_random_burst_seq");
    super.new(name);
    num_txn = 100;  base = 32'h0001_0000;  window = 1024;  max_len = 15;  write_pct = 50;  num_ids = 8;  wrap_en = 1;  fixed_en = 1;
  endfunction

  virtual function void response_handler(uvm_sequence_item response);
    n_rsp++;
    foreach (pend[i]) if (pend[i].get_transaction_id() == response.get_transaction_id()) begin
      pend.delete(i);
      -> pend_changed;
      break;
    end
  endfunction

  // dia chi byte thap nhat va cao nhat cua mot burst
  static function void span(axi_seq_item t, output bit [31:0] lo, output bit [31:0] hi);
    int unsigned nb = 1 << t.size, total = (t.len + 1) * nb;
    case (t.burst)
      AXI_BURST_WRAP:  begin lo = (t.addr / total) * total;  hi = lo + total - 1; end
      AXI_BURST_FIXED: begin lo = t.addr;                    hi = (t.addr / nb) * nb + nb - 1; end
      default:         begin lo = t.addr;                    hi = (t.addr / nb) * nb + total - 1; end
    endcase
  endfunction

  function bit conflicts(axi_seq_item t);
    bit [31:0] lo, hi, plo, phi;
    span(t, lo, hi);
    foreach (pend[i]) begin
      if (t.direction != AXI_WRITE && pend[i].direction != AXI_WRITE) continue;
      span(pend[i], plo, phi);
      if (lo <= phi && plo <= hi) return 1;
    end
    return 0;
  endfunction

  virtual task body();
    if (get_cfg() != null) data_bytes = bus_bytes();
    use_response_handler(1);
    for (int t = 0; t < num_txn; t++) begin
      axi_seq_item it = new_item($sformatf("rnd_%0d", t));
      bit is_wr = ($urandom_range(0, 99) < write_pct);
      // cac ma AxCACHE ma A4.4 cho phep (Non-modifiable thi phai Non-cacheable)
      bit [3:0] legal_cache[] = '{4'b0000, 4'b0001, 4'b0010, 4'b0011, 4'b0110, 4'b0111, 4'b1010, 4'b1011, 4'b1110, 4'b1111};
      bit [3:0] q = random_attr ? $urandom_range(0, 15) : 0;
      bit [3:0] rg = random_attr ? $urandom_range(0, 15) : 0;
      bit [2:0] pr = random_attr ? $urandom_range(0, 7) : 0;
      bit [31:0] wb = bases.size() ? bases[$urandom_range(0, bases.size() - 1)] : base;
      int unsigned bus_size = $clog2(data_bytes);
      bit [3:0] ca = random_attr ? legal_cache[$urandom_range(0, legal_cache.size() - 1)] : 0;
      // randomize va doi het xung dot thu tu truoc start_item: sequence
      // khong duoc ton thoi gian giua start_item va finish_item
      if (!it.randomize() with {
            direction == (is_wr ? AXI_WRITE : AXI_READ);
            id < num_ids;
            delay inside {[0:2]};
            lock == AXI_LOCK_NORMAL;
            qos == q;  region == rg;  prot == pr;  cache == ca;
            burst != AXI_BURST_RSVD;
            !wrap_en  -> burst != AXI_BURST_WRAP;
            !fixed_en -> burst != AXI_BURST_FIXED;
            len <= max_len;
            !local::narrow_en -> size == local::bus_size;
            local::full_strb -> (size == local::bus_size && addr % local::data_bytes == 0);
            if (local::full_strb) foreach (strb[i]) strb[i] == '1;
            addr inside {[local::wb : local::wb + window - 1]};
            (64'(addr) + ((len + 1) << size)) <= (64'(local::wb) + window);
            (burst == AXI_BURST_INCR) -> ((addr & 32'hFFF) + ((len + 1) << size) <= 4096);
            (burst == AXI_BURST_FIXED) -> (addr % (1 << size) == 0);
          })
        `uvm_error(get_type_name(), "Randomization failed")
      if (conflicts(it)) begin
        n_hazard_waits++;
        while (conflicts(it)) @(pend_changed);
      end
      pend.push_back(it);
      start_item(it);
      finish_item(it);
      n_sent++;
      if (is_wr) n_wr++; else n_rd++;
      n_by_burst[it.burst]++;
    end
    // moi response (B / RLAST) phai ve truoc khi sequence ket thuc
    wait (n_rsp == n_sent);
    `uvm_info(get_type_name(), $sformatf("%0d-bit bus: %0d transactions (%0d writes, %0d reads), FIXED=%0d INCR=%0d WRAP=%0d, %0d ordering waits",
              data_bytes * 8, n_sent, n_wr, n_rd, n_by_burst[AXI_BURST_FIXED], n_by_burst[AXI_BURST_INCR], n_by_burst[AXI_BURST_WRAP], n_hazard_waits), UVM_LOW)
  endtask
endclass

`endif
