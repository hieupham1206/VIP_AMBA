`ifndef AHB_MASTER_SEQ_LIB_SV
`define AHB_MASTER_SEQ_LIB_SV

typedef class ahb_burst_seq;

// Mot lenh ghi don (HBURST = SINGLE).
//   addr, data   dia chi va du lieu ghi (du lieu nam o 2^size byte thap; driver
//                dat len cac byte lane do HADDR chon)
//   size, prot, lock, delay   HSIZE, HPROT, HMASTLOCK, so chu ky IDLE truoc do
//   wait_resp    1: doi het data phase (resp hop le)
//   chk_resp     1: bao loi neu response khac exp_resp
//                (keo theo wait_resp)
class ahb_master_single_write_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_single_write_seq)

  rand bit [AHB_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [AHB_MAX_DATA_WIDTH-1:0] data;
  rand ahb_size_e                   size;
  rand bit [3:0]                    prot;
  rand bit                          lock;
  rand int unsigned                 delay;
  rand bit                          wait_resp;
  rand bit                          chk_resp;
  rand ahb_resp_e                   exp_resp;
  int unsigned                      data_bytes = 4;   // do rong bus (lay tu agent)

  ahb_resp_e                        resp;

  constraint c_defaults {
    soft size == AHB_SIZE_32;
    (1 << size) <= data_bytes;
    soft lock == 0;
    soft delay == 0;
    soft wait_resp == 0;
    soft chk_resp == 0;
    soft exp_resp == AHB_OKAY;
  }

  function new(string name = "ahb_master_single_write_seq");
    super.new(name);
    size = AHB_SIZE_32;
    prot = 4'b0011;
  endfunction

  function void pre_randomize();
    if (get_cfg() != null) data_bytes = bus_bytes();
  endfunction

  virtual task body();
    bit wait_it = wait_resp || chk_resp;
    req = new_item("write_item");
    start_item(req);
    if (!req.randomize() with {
          addr == local::addr;  wdata == local::data;  size == local::size;
          direction == AHB_WRITE;  trans == AHB_NONSEQ;  burst == AHB_SINGLE;
          prot == local::prot;  lock == local::lock;  delay == local::delay;
        })
      `uvm_error(get_type_name(), "Randomization failed")
    req.want_response = wait_it;
    finish_item(req);
    if (wait_it) begin
      get_response(rsp);
      resp = rsp.resp;
      if (chk_resp && resp != exp_resp)
        `uvm_error(get_type_name(), $sformatf("Write 0x%08h: response %s, expected %s", addr, resp.name(), exp_resp.name()))
    end
  endtask
endclass

// Mot lenh doc don.
//   addr, size, prot, lock, delay   giong ahb_master_single_write_seq
//   wait_resp    1: doi data phase; luc do rdata / resp moi hop le
//   exp_mask     cac bit cua rdata duoc so voi exp_data (0: khong so)
//   chk_resp     1: bao loi neu response khac exp_resp
//   rdata        du lieu doc, 2^size byte thap (output, 4 trang thai)
// Co kiem tra (exp_mask != 0 hoac chk_resp) thi keo theo wait_resp; neu khong
// sequence tra ve ngay khi address duoc nhan va cac lenh doc van pipeline (de
// scoreboard kiem tra du lieu).
class ahb_master_single_read_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_single_read_seq)

  rand bit [AHB_MAX_ADDR_WIDTH-1:0] addr;
  rand ahb_size_e                   size;
  rand bit [3:0]                    prot;
  rand bit                          lock;
  rand int unsigned                 delay;
  rand bit                          wait_resp;
  rand bit [AHB_MAX_DATA_WIDTH-1:0] exp_data;
  rand bit [AHB_MAX_DATA_WIDTH-1:0] exp_mask;
  rand bit                          chk_resp;
  rand ahb_resp_e                   exp_resp;
  int unsigned                      data_bytes = 4;

  logic [AHB_MAX_DATA_WIDTH-1:0]    rdata;
  ahb_resp_e                        resp;

  constraint c_defaults {
    soft size == AHB_SIZE_32;
    (1 << size) <= data_bytes;
    soft lock == 0;
    soft delay == 0;
    soft wait_resp == 0;
    soft exp_mask == 0;
    soft chk_resp == 0;
    soft exp_resp == AHB_OKAY;
  }

  function new(string name = "ahb_master_single_read_seq");
    super.new(name);
    size = AHB_SIZE_32;
    prot = 4'b0011;
  endfunction

  function void pre_randomize();
    if (get_cfg() != null) data_bytes = bus_bytes();
  endfunction

  virtual task body();
    bit wait_it = wait_resp || chk_resp || (exp_mask != 0);
    req = new_item("read_item");
    start_item(req);
    if (!req.randomize() with {
          addr == local::addr;  size == local::size;
          direction == AHB_READ;  trans == AHB_NONSEQ;  burst == AHB_SINGLE;
          prot == local::prot;  lock == local::lock;  delay == local::delay;
        })
      `uvm_error(get_type_name(), "Randomization failed")
    req.want_response = wait_it;
    finish_item(req);
    if (!wait_it) return;
    get_response(rsp);
    rdata = lane_data(rsp.rdata, addr, size);
    resp  = rsp.resp;
    if (exp_mask != 0 && (rdata & exp_mask) !== (exp_data & exp_mask))
      `uvm_error(get_type_name(), $sformatf("Read 0x%08h: data 0x%08h, expected 0x%08h (mask 0x%08h)",
                 addr, rdata, exp_data, exp_mask))
    if (chk_resp && resp != exp_resp)
      `uvm_error(get_type_name(), $sformatf("Read 0x%08h: response %s, expected %s", addr, resp.name(), exp_resp.name()))
  endtask
endclass

// Ghi, roi doc lai dung dia chi do va so sanh (tu kiem tra,
// khong can scoreboard).
class ahb_master_write_read_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_write_read_seq)

  rand bit [AHB_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [AHB_MAX_DATA_WIDTH-1:0] data;
  rand ahb_size_e                   size;
  rand bit                          check;

  bit                               data_match;
  logic [AHB_MAX_DATA_WIDTH-1:0]    rdata;

  constraint c_defaults { soft size == AHB_SIZE_32; soft check == 1; }

  function new(string name = "ahb_master_write_read_seq");
    super.new(name);
    size  = AHB_SIZE_32;
    check = 1;
  endfunction

  virtual task body();
    ahb_master_single_write_seq wr;
    ahb_master_single_read_seq  rd;
    bit [AHB_MAX_DATA_WIDTH-1:0] mask;
    for (int b = 0; b < (1 << size); b++) mask[b*8 +: 8] = 8'hFF;   // 2^size byte cua transfer
    `uvm_do_with(wr, { addr == local::addr; data == local::data; size == local::size; })
    `uvm_do_with(rd, { addr == local::addr; size == local::size; wait_resp == 1; })
    rdata = rd.rdata;
    data_match = ((rdata & mask) === (data & mask));
    if (check && !data_match)
      `uvm_error(get_type_name(), $sformatf("FAIL: addr=0x%08h write=0x%08h read=0x%08h", addr, data, rdata))
  endtask
endclass

// Burst INCR khong dinh do dai gom `length` word (HBURST = INCR)
class ahb_master_incr_burst_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_incr_burst_seq)

  rand int unsigned    length;
  rand bit [31:0]      start_addr;
  rand ahb_direction_e write_type;

  constraint length_c { soft length inside {[4:16]}; length inside {[1:16]}; }

  function new(string name = "ahb_master_incr_burst_seq");
    super.new(name);
    length = 4;
  endfunction

  virtual task body();
    ahb_burst_seq b;
    `uvm_do_with(b, { start_addr == local::start_addr; burst == AHB_INCR; num_beats == local::length;
                      size == AHB_SIZE_32; direction == local::write_type; collect_rdata == 0; })
  endtask
endclass

// Burst WRAP4 / WRAP8 / WRAP16 theo word
class ahb_master_wrap_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_wrap_seq)

  rand bit [31:0]      start_addr;
  rand ahb_direction_e write_type;
  rand ahb_burst_e     burst_type;

  constraint burst_c { burst_type inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16}; }
  constraint addr_c  { start_addr[1:0] == 2'b00; }

  function new(string name = "ahb_master_wrap_seq");
    super.new(name);
    burst_type = AHB_WRAP4;
  endfunction

  virtual task body();
    ahb_burst_seq b;
    `uvm_do_with(b, { start_addr == local::start_addr; burst == local::burst_type;
                      size == AHB_SIZE_32; direction == local::write_type; collect_rdata == 0; })
  endtask
endclass

// Sequence loi: burst INCR4 vuot bien 1KB tai 0x400
// (protocol checker phai bat duoc)
class ahb_cross_1kb_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_cross_1kb_seq)

  function new(string name = "ahb_cross_1kb_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] a = 32'h0000_03F8;
    `uvm_info(get_type_name(), "Starting 1KB Crossing (Negative) Sequence", UVM_LOW)
    for (int i = 0; i < 4; i++) begin
      req = new_item("req");
      start_item(req);
      if (!req.randomize() with { addr == a; direction == AHB_WRITE; trans == ((i == 0) ? AHB_NONSEQ : AHB_SEQ);
                                  size == AHB_SIZE_32; burst == AHB_INCR4; })
        `uvm_error(get_type_name(), "Randomization failed")
      finish_item(req);
      a += 4;
    end
  endtask
endclass

// Mot burst AHB mo ta o muc burst: sequence tu sinh cac beat NONSEQ /
// SEQ voi dia chi INCR hoac WRAP, cac chu ky BUSY (neu co) va
// HMASTLOCK, va (khi bat collect_rdata) tra ve du lieu doc cua tung beat.
//   num_beats   so beat cua burst INCR khong dinh do dai (burst khac thi do HBURST quy dinh)
//   wdata[i]    du lieu ghi cua beat i, o 2^HSIZE byte thap
//   rdata[i]    du lieu doc cua beat i, o 2^HSIZE byte thap (collect_rdata = 1)
//   resp[i]     response cua beat i (collect_rdata = 1)
// Cac beat gui lien nhau: burst co do dai co dinh khong duoc chen IDLE,
// nen du lieu doc duoc gom sau beat cuoi.
class ahb_burst_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_burst_seq)

  rand bit [31:0]      start_addr;
  rand ahb_burst_e     burst;
  rand ahb_size_e      size;
  rand ahb_direction_e direction;
  rand bit             lock;
  rand int unsigned    num_beats;
  rand int unsigned    n_beats;           // so beat cua burst (giai tu HBURST / num_beats)
  rand int unsigned    max_busy;          // so chu ky BUSY truoc beat SEQ: 0..max_busy
  rand bit [AHB_MAX_DATA_WIDTH-1:0] wdata[];
  rand bit [3:0]       prot;
  rand bit             collect_rdata;     // 1: doi cac data phase, dien rdata / resp
  int unsigned         data_bytes   = 4;  // do rong bus du lieu tinh bang byte (lay tu agent)

  logic [AHB_MAX_DATA_WIDTH-1:0] rdata[$];
  ahb_resp_e                     resp[$];

  constraint c_defaults {
    soft burst == AHB_INCR4;  soft size == AHB_SIZE_32;  soft lock == 0;
    soft max_busy == 0;  max_busy <= 3;  soft prot == 4'b0011;
    soft collect_rdata == 1;
    num_beats inside {[1:16]};
    (burst == AHB_SINGLE) -> n_beats == 1;
    (burst == AHB_INCR)   -> n_beats == num_beats;
    (burst inside {AHB_WRAP4,  AHB_INCR4})  -> n_beats == 4;
    (burst inside {AHB_WRAP8,  AHB_INCR8})  -> n_beats == 8;
    (burst inside {AHB_WRAP16, AHB_INCR16}) -> n_beats == 16;
    wdata.size() == n_beats;
    (1 << size) <= data_bytes;
    start_addr % (1 << size) == 0;
    // Burst INCR khong duoc vuot bien 1KB (burst WRAP thi khong the vuot)
    !(burst inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16}) ->
      (start_addr % 1024) + n_beats * (1 << size) <= 1024;
  }

  function new(string name = "ahb_burst_seq");
    super.new(name);
    collect_rdata = 1;
  endfunction

  function void pre_randomize();
    if (get_cfg() != null) data_bytes = bus_bytes();
  endfunction

  function int unsigned beats();
    case (burst)
      AHB_SINGLE:             return 1;
      AHB_WRAP4,  AHB_INCR4:  return 4;
      AHB_WRAP8,  AHB_INCR8:  return 8;
      AHB_WRAP16, AHB_INCR16: return 16;
      default:                return num_beats;   // AHB_INCR
    endcase
  endfunction

  function bit [31:0] beat_addr(int i);
    int unsigned nb = 1 << size;
    if (burst inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16}) begin
      int unsigned wb = beats() * nb;
      bit [31:0]   base = (start_addr / wb) * wb;
      return base + ((start_addr - base + i * nb) % wb);
    end
    return start_addr + i * nb;
  endfunction

  virtual task body();
    int ids[$];
    int unsigned n = beats();
    if (collect_rdata) set_response_queue_depth(-1);
    rdata.delete();  resp.delete();
    for (int i = 0; i < n; i++) begin
      int unsigned nbusy = (i == 0) ? 0 : $urandom_range(0, max_busy);   // BUSY chi dung truoc beat SEQ
      req = new_item($sformatf("beat_%0d", i));
      start_item(req);
      if (!req.randomize() with {
            addr == local::beat_addr(i);  burst == local::burst;  size == local::size;
            direction == local::direction;  prot == local::prot;  lock == local::lock;
            trans == ((i == 0) ? AHB_NONSEQ : AHB_SEQ);
            busy_cycles == nbusy;
            delay == 0;
          })
        `uvm_error(get_type_name(), "Randomization failed")
      req.wdata = (direction == AHB_WRITE) ? wdata[i] : '0;
      req.want_response = collect_rdata;
      finish_item(req);
      ids.push_back(req.get_transaction_id());
    end
    if (collect_rdata)
      foreach (ids[i]) begin
        ahb_seq_item r;
        int unsigned lane = beat_addr(i) % data_bytes;
        logic [AHB_MAX_DATA_WIDTH-1:0] v = '0;
        get_response(r, ids[i]);
        for (int b = 0; b < (1 << size); b++) v[b*8 +: 8] = r.rdata[(lane + b)*8 +: 8];
        rdata.push_back(v);
        resp.push_back(r.resp);
      end
  endtask
endclass

// Duyet bo nho: ghi moi word trong [start_addr:end_addr] bang pattern
// tinh tu dia chi cua no, roi doc lai tung word (scoreboard kiem tra,
// va sequence cung kiem tra khi check = 1)
class ahb_master_addr_sweep_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_master_addr_sweep_seq)

  rand bit [31:0] start_addr;
  rand bit [31:0] end_addr;
  rand bit        check;

  constraint c_defaults {
    soft start_addr == 0;  soft end_addr == 32'h0000_00FF;  start_addr <= end_addr;
    start_addr[1:0] == 0;  soft check == 0;
  }

  function new(string name = "ahb_master_addr_sweep_seq");
    super.new(name);
    end_addr = 32'h0000_00FF;
  endfunction

  function bit [31:0] pattern(bit [31:0] a);
    return 32'h5EE0_0000 + (a >> 2);
  endfunction

  virtual task body();
    ahb_master_single_write_seq wr;
    ahb_master_single_read_seq  rd;
    for (longint unsigned a = start_addr; a <= end_addr; a += 4)
      `uvm_do_with(wr, { addr == a; data == local::pattern(a); size == AHB_SIZE_32; })
    for (longint unsigned a = start_addr; a <= end_addr; a += 4)
      `uvm_do_with(rd, { addr == a; size == AHB_SIZE_32; exp_data == local::pattern(a);
                         exp_mask == (local::check ? 32'hFFFF_FFFF : 0); })
  endtask
endclass

`endif // AHB_MASTER_SEQ_LIB_SV
