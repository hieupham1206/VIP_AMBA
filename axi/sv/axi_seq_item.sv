`ifndef AXI_SEQ_ITEM_SV
`define AXI_SEQ_ITEM_SV

class axi_seq_item extends uvm_sequence_item;

  // Loai transaction
  rand axi_direction_e direction;

  // Kenh dia chi - do rong dung hang so MAX, do rong that do config quyet dinh
  rand bit [AXI_MAX_ID_WIDTH-1:0]   id;
  rand bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [7:0]  len;
  rand bit [2:0]  size;
  rand axi_burst_e burst;

  // Lock / Cache / Prot / QoS / Region / User (AXI4)
  rand axi_lock_e  lock;
  rand bit [3:0]   cache;
  rand bit [2:0]   prot;
  rand bit [3:0]   qos;
  rand bit [3:0]   region;
  rand bit         user;

  // Mang du lieu (kich thuoc theo len)
  rand logic [AXI_MAX_DATA_WIDTH-1:0] data[$];   // du lieu ghi / du lieu doc (4 trang thai: scoreboard thay duoc X)
  rand bit [AXI_MAX_STRB_WIDTH-1:0] strb[$];

  // Response (driver/monitor dien vao, moi beat R mot phan tu hoac mot cai cho B;
  // sequence cua slave gan resp[0] va resp_delay de chon cach tra loi cua
  // slave active)
  axi_resp_e resp[$];
  rand int unsigned resp_delay;   // so chu ky tu luc request xong toi response; monitor do
  bit               aborted;      // bi cat ngang do reset bus

  // Timing cua master
  rand int delay;                 // so chu ky truoc address phase (monitor do)

  // Tiem loi giao thuc (thuong gan tu callback axi_master_driver_cb)
  axi_inject_e inject = AXI_INJ_NONE;

  // Che do giao thuc (config gan, khong random)
  axi_protocol_e protocol = AXI4;

  // Do rong bus du lieu (config gan, khong random)
  int unsigned data_width = `AXI_IF_DATA_WIDTH;

  // copy / compare / print viet tay (do_copy, do_compare, do_print)
  // thay cho macro uvm_field_*
  `uvm_object_utils(axi_seq_item)

  // Constraints
  constraint c_delay {
    delay inside {[0:10]};
  }

  constraint c_default_signals {
    // Mac dinh: truy cap thuong, khong cache, unprivileged, khong QoS, khong region
    soft lock   == AXI_LOCK_NORMAL;
    soft cache  == 4'b0000;
    soft prot   == 3'b000;
    soft qos    == 4'b0000;
    soft region == 4'b0000;
    soft user   == 1'b0;
    soft resp_delay == 0;
    resp_delay < 1000;
  }

  constraint c_size_len {
    // Size toi da theo do rong bus du lieu: 32b->2, 64b->3, 128b->4, v.v.
    size <= $clog2(data_width / 8);
    data.size() == len + 1;
    strb.size() == len + 1;
    if (burst == AXI_BURST_FIXED) {
      len <= 15; // AXI4: burst FIXED dai 1 toi 16 beat
    }
    if (burst == AXI_BURST_WRAP) {
      len inside {1, 3, 7, 15}; // AXI4: do dai burst WRAP: 2, 4, 8, 16
      (addr % (1 << size)) == 0; // AXI4: dia chi bat dau cua WRAP phai can theo size
    }
  }

  // Constraint cho AXI4-Lite (bat khi protocol == AXI4_LITE)
  constraint c_lite_mode {
    if (protocol == AXI4_LITE) {
      len  == 0;                    // Chi transfer don
      size == $clog2(data_width / 8); // Ca do rong du lieu
      burst == AXI_BURST_INCR;     // Chi INCR
      lock == AXI_LOCK_NORMAL;     // LITE khong co exclusive
    }
  }

  // Constraint cho exclusive access
  constraint c_exclusive {
    if (lock == AXI_LOCK_EXCLUSIVE) {
      // Burst exclusive phai co so beat la luy thua 2 (1,2,4,8,16)
      len inside {0, 1, 3, 7, 15};
      // Tong so byte exclusive <= 128
      ((len + 1) << size) <= 128;
      // Dia chi phai can theo tong kich thuoc transfer
      addr[6:0] == (addr[6:0] & ~(((len + 1) << size) - 1));
    }
  }

  function new(string name = "axi_seq_item");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    axi_seq_item r;
    if (!$cast(r, rhs)) `uvm_fatal("AXI_SEQ_ITEM", "Cast failed in do_copy")
    super.do_copy(rhs);
    direction = r.direction;  id = r.id;  addr = r.addr;  len = r.len;  size = r.size;
    burst = r.burst;  lock = r.lock;  cache = r.cache;  prot = r.prot;  qos = r.qos;
    region = r.region;  user = r.user;
    data = r.data;  strb = r.strb;  resp = r.resp;
    resp_delay = r.resp_delay;  aborted = r.aborted;  delay = r.delay;
    inject = r.inject;  protocol = r.protocol;  data_width = r.data_width;
  endfunction

  // cac truong request, du lieu va response
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    axi_seq_item r;
    if (!$cast(r, rhs)) return 0;
    if (!super.do_compare(rhs, comparer)) return 0;
    if (direction != r.direction || id != r.id || addr != r.addr || len != r.len ||
        size != r.size || burst != r.burst || lock != r.lock || cache != r.cache ||
        prot != r.prot || qos != r.qos || region != r.region || user != r.user)
      return 0;
    if (data.size() != r.data.size() || strb.size() != r.strb.size() || resp.size() != r.resp.size())
      return 0;
    foreach (data[i]) if (data[i] !== r.data[i]) return 0;
    foreach (strb[i]) if (strb[i] != r.strb[i]) return 0;
    foreach (resp[i]) if (resp[i] != r.resp[i]) return 0;
    return 1;
  endfunction

  virtual function void do_print(uvm_printer printer);
    super.do_print(printer);
    printer.print_string("direction",  direction.name());
    printer.print_string("id",         $sformatf("%0d", id));
    printer.print_string("addr",       $sformatf("0x%0h", addr));
    printer.print_string("len",        $sformatf("%0d", len));
    printer.print_string("size",       $sformatf("%0d", size));
    printer.print_string("burst",      burst.name());
    printer.print_string("lock",       lock.name());
    printer.print_string("cache",      $sformatf("0x%0h", cache));
    printer.print_string("prot",       $sformatf("%0d", prot));
    printer.print_string("qos",        $sformatf("%0d", qos));
    printer.print_string("region",     $sformatf("%0d", region));
    printer.print_string("user",       $sformatf("%0d", user));
    foreach (data[i]) printer.print_string($sformatf("data[%0d]", i), $sformatf("0x%0h", data[i]));
    foreach (strb[i]) printer.print_string($sformatf("strb[%0d]", i), $sformatf("0x%0h", strb[i]));
    foreach (resp[i]) printer.print_string($sformatf("resp[%0d]", i), resp[i].name());
    printer.print_string("resp_delay", $sformatf("%0d", resp_delay));
    printer.print_string("delay",      $sformatf("%0d", delay));
    printer.print_string("aborted",    $sformatf("%0d", aborted));
    printer.print_string("inject",     inject.name());
  endfunction

  virtual function string convert2string();
    return $sformatf("AXI %s id=%0d addr=0x%0h len=%0d size=%0d %s lock=%s%s",
                     direction.name(), id, addr, len, size, burst.name(), lock.name(),
                     resp.size() ? {" resp=", resp[0].name()} : "");
  endfunction

  // Tinh dia chi cua mot beat trong burst (xu ly FIXED, INCR, WRAP, va dia chi khong can)
  function bit [AXI_MAX_ADDR_WIDTH-1:0] get_beat_addr(int beat_idx);
    int unsigned num_bytes = (1 << size);
    int unsigned burst_len = len + 1;
    int unsigned wrap_boundary = num_bytes * burst_len;
    bit [AXI_MAX_ADDR_WIDTH-1:0] aligned_start = (addr / num_bytes) * num_bytes;

    if (burst == AXI_BURST_FIXED) begin
      return addr;
    end else if (burst == AXI_BURST_WRAP) begin
      bit [AXI_MAX_ADDR_WIDTH-1:0] wrap_base = (addr / wrap_boundary) * wrap_boundary;
      // tinh theo offset: wrap_base + wrap_boundary bi tran khi block nam o dinh bo nho
      return wrap_base + ((aligned_start - wrap_base + beat_idx * num_bytes) % wrap_boundary);
    end else begin
      // INCR (ho tro beat 0 khong can)
      if (beat_idx == 0) return addr;
      else return aligned_start + (beat_idx * num_bytes);
    end
  endfunction

  // Tu tinh cac byte lane WSTRB dang dung cho transfer narrow va khong can
  function void compute_wstrb();
    int bus_bytes = (data_width > 0) ? (data_width / 8) : AXI_MAX_STRB_WIDTH;
    int num_bytes = (1 << size);
    strb.delete();
    for (int i = 0; i <= len; i++) begin
      bit [AXI_MAX_ADDR_WIDTH-1:0] beat_addr = get_beat_addr(i);
      bit [AXI_MAX_ADDR_WIDTH-1:0] bus_base = (beat_addr / bus_bytes) * bus_bytes;
      // A3.4.2: cac lane tu dia chi beat (co the khong can) toi het container
      // can theo size chua no
      int lower_lane = beat_addr - bus_base;
      int upper_lane = ((beat_addr / num_bytes) * num_bytes - bus_base) + num_bytes - 1;
      bit [AXI_MAX_STRB_WIDTH-1:0] beat_strb = '0;
      if (upper_lane >= bus_bytes) upper_lane = bus_bytes - 1;
      for (int lane = lower_lane; lane <= upper_lane; lane++) begin
        beat_strb[lane] = 1'b1;
      end
      strb.push_back(beat_strb);
    end
  endfunction

  function void post_randomize();
    bit [AXI_MAX_STRB_WIDTH-1:0] user_strb[$];
    super.post_randomize();
    if (direction != AXI_WRITE) return;
    // Strobe hop le mac dinh neu chua khoi tao
    if (strb.size() == 0 || strb[0] == '0) begin
      compute_wstrb();
      return;
    end
    // Strobe random/thua duoc giu lai, nhung gioi han trong cac byte lane dang dung
    // cua tung beat (A3.4.3: WSTRB chi duoc CAO o lane co du lieu hop le)
    user_strb = strb;
    compute_wstrb();
    foreach (strb[i]) if (i < user_strb.size()) strb[i] &= user_strb[i];
  endfunction

endclass : axi_seq_item

`endif
