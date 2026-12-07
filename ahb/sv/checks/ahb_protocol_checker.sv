`ifndef AHB_PROTOCOL_CHECKER_SV
`define AHB_PROTOCOL_CHECKER_SV

// Protocol checker AHB (ARM IHI 0033A, AHB)
//   - address/control phai on dinh khi HREADY thap, tru cac truong hop
//     dac ta cho phep (IDLE->NONSEQ, BUSY->SEQ, INCR BUSY->bat ky,
//     huy trong luc tra ERROR)
//   - thu tu HTRANS, theo doi burst (dia chi tung beat, thuoc tinh
//     khong doi, do dai, ket thuc som, bien 1KB)
//   - ERROR hai chu ky, OKAY khong wait cho IDLE/BUSY
//   - kiem tra data phase (HWDATA giu nguyen khi cho, khong X tren lane dang dung)
//   - gia tri reset, kiem tra X/Z
// Rule muc khuyen nghi dung check_rec(): mac dinh UVM_WARNING,
// UVM_ERROR khi bat strict mode (+VIP_STRICT).
class ahb_protocol_checker extends uvm_component;
  `uvm_component_utils(ahb_protocol_checker)

  virtual ahb_if vif;
  ahb_agent_cfg cfg;

  int unsigned error_count = 0;
  int unsigned warn_count  = 0;
  int unsigned check_count = 0;
  int unsigned rule_errors[string];
  int unsigned rule_warnings[string];

  localparam bit [1:0] IDLE = 2'b00, BUSY = 2'b01, NONSEQ = 2'b10, SEQ = 2'b11;
  localparam bit [2:0] SINGLE = 3'b000, INCR = 3'b001;

  // Theo doi trang thai ben trong
  bit in_data_phase;
  bit [1:0] prev_htrans;
  bit       prev_hready;
  bit       prev_hresp;
  bit [1:0]  err_htrans;   // address phase dang cho trong chu ky ERROR thu nhat
  bit [31:0] err_haddr;
  bit [31:0] saved_haddr;
  bit [1:0]  saved_htrans;
  bit [2:0]  saved_hsize;
  bit [2:0]  saved_hburst;
  bit        saved_hwrite;
  bit [3:0]  saved_hprot;
  logic      saved_hlock;
  int        dp_wait_cnt;   // so wait state cua data phase hien tai

  int expected_beats = 0;
  int hready_wait_cnt = 0;

  // theo doi burst (cap nhat khi address phase duoc nhan, HREADY=1)
  bit        b_active;      // dang trong burst (sau mot NONSEQ khong phai SINGLE)
  bit [2:0]  b_burst;
  bit [2:0]  b_size;
  bit        b_write;
  bit [3:0]  b_prot;
  logic      b_lock;
  int        b_left;        // so beat con lai cua burst co do dai co dinh
  bit [31:0] b_next;        // dia chi cua beat tiep theo
  bit [31:0] b_wrap_lo;     // bien WRAP
  int        b_wrap_bytes;
  bit        err_seen;      // da co ERROR tu NONSEQ gan nhat (cho phep huy)
  logic      last_lock;     // HMASTLOCK cua NONSEQ/SEQ duoc nhan gan nhat

  // theo doi data phase
  bit        dp_active;     // data phase hien tai thuoc mot NONSEQ/SEQ
  bit        dp_sel;        // ... duoc chon tren bus nay (HSEL): thay duoc HRESP cua no o day
  bit        dp_write;
  bit [31:0] dp_addr;
  bit [2:0]  dp_size;
  bit        dp_idle_busy;  // data phase hien tai thuoc IDLE/BUSY
  bit        dp_waited;     // mau truoc la wait state cua data phase nay
  logic [1023:0] dp_hwdata;

  function new(string name = "ahb_protocol_checker", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(ahb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "ahb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Rule cau hinh: bus du lieu tu 8 den 1024 bit, la luy thua cua 2 (IHI 0033A 6.2)
  virtual function void start_of_simulation_phase(uvm_phase phase);
    super.start_of_simulation_phase(phase);
    check_rule("AHB_BUS_WIDTH", cfg.data_width inside {8, 16, 32, 64, 128, 256, 512, 1024},
               $sformatf("AHB data bus of %0d bits: must be 8, 16, 32, 64, 128, 256, 512 or 1024 bits", cfg.data_width));
  endfunction

  virtual task run_phase(uvm_phase phase);
    fork
      check_reset_values();
    join_none
    @(posedge vif.HRESETn);
    reset_state();
    fork
      monitor_fsm();
      check_error_response();
    join_none
  endtask

  function void reset_state();
    prev_hready = 1;
    prev_htrans = IDLE;
    prev_hresp  = 0;
    saved_htrans = IDLE;
    b_active = 0;
    err_seen = 0;
    last_lock = 1'b0;
    dp_active = 0;
    dp_idle_busy = 0;
    dp_waited = 0;
    expected_beats = 0;
    hready_wait_cnt = 0;
  endfunction

  function int burst_beats(bit [2:0] hburst);
    case (hburst)
      3'b010, 3'b011: return 4;
      3'b100, 3'b101: return 8;
      3'b110, 3'b111: return 16;
      default:        return 1;
    endcase
  endfunction

  function bit is_wrap(bit [2:0] hburst);
    return hburst inside {3'b010, 3'b100, 3'b110};
  endfunction

  // Dia chi beat tiep theo cua burst dang theo doi, sau dia chi a
  function bit [31:0] next_beat(bit [31:0] a);
    bit [31:0] n = a + (1 << b_size);
    // tinh theo offset: b_wrap_lo + b_wrap_bytes bi tran khi block nam o dinh bo nho
    if (is_wrap(b_burst)) n = b_wrap_lo + ((n - b_wrap_lo) % b_wrap_bytes);
    return n;
  endfunction

  // Mask byte lane cua mot transfer (little-endian)
  function logic [1023:0] lane_mask(bit [31:0] addr, bit [2:0] size);
    int nbytes = cfg.data_width / 8;
    int off = (nbytes > 0) ? (addr % nbytes) & ~((1 << size) - 1) : 0;
    logic [1023:0] m = '0;
    for (int i = 0; i < (1 << size) && off + i < 128; i++) m[(off + i) * 8 +: 8] = 8'hFF;
    return m;
  endfunction

  virtual task monitor_fsm();
    forever begin
      @(vif.monitor_cb);

      if (!vif.HRESETn) begin
        reset_state();
        continue;
      end

      // 1. Kiem tra Z/X
      check_no_x_signals();

      // 2. Can dia chi va kich thuoc transfer
      if (vif.monitor_cb.HTRANS == NONSEQ || vif.monitor_cb.HTRANS == SEQ) begin
        case (vif.monitor_cb.HSIZE)
          3'b001: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[0] == 1'b0, "16-bit unaligned access");
          3'b010: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[1:0] == 2'b00, "32-bit unaligned access");
          3'b011: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[2:0] == 3'b000, "64-bit unaligned access");
          3'b100: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[3:0] == 4'b0000, "128-bit unaligned access");
          3'b101: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[4:0] == 5'b00000, "256-bit unaligned access");
          3'b110: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[5:0] == 6'b000000, "512-bit unaligned access");
          3'b111: check_rule("ALIGNMENT", vif.monitor_cb.HADDR[6:0] == 7'b0000000, "1024-bit unaligned access");
        endcase
        check_rule("HSIZE_LIMIT", (8 << vif.monitor_cb.HSIZE) <= cfg.data_width,
                   $sformatf("HSIZE=%0d (%0d bits) exceeds the %0d-bit data bus",
                             vif.monitor_cb.HSIZE, 8 << vif.monitor_cb.HSIZE, cfg.data_width));
      end

      // IHI 0033A 3.5: dia chi cua transfer IDLE cung phai can
      if (vif.monitor_cb.HTRANS === IDLE && !$isunknown({vif.monitor_cb.HADDR, vif.monitor_cb.HSIZE}))
        check_rule("IDLE_ALIGNMENT", (vif.monitor_cb.HADDR & ((1 << vif.monitor_cb.HSIZE) - 1)) == 0,
                   $sformatf("IDLE transfer address 0x%08h not aligned to HSIZE=%0d", vif.monitor_cb.HADDR, vif.monitor_cb.HSIZE));

      // 3. Kiem tra chuyen trang thai HTRANS
      if (prev_hready) begin
        if (prev_htrans == IDLE && vif.monitor_cb.HTRANS == SEQ)
          check_rule("HTRANS_IDLE_TO_SEQ", 1'b0, "SEQ transfer cannot directly follow IDLE");
        if (prev_htrans == BUSY && saved_hburst != INCR &&
            (vif.monitor_cb.HTRANS == IDLE || vif.monitor_cb.HTRANS == NONSEQ))
          check_rule("HTRANS_BUSY_TO_NONSEQ_IDLE", 1'b0, "BUSY in a fixed-length burst must be followed by SEQ or BUSY");
      end

      // Dem so beat cua burst co dinh va bien 1KB, tren address phase duoc nhan
      // (NONSEQ co the xuat hien khi HREADY thap, vi du o cong slave cua
      // interconnect multi-layer, va chi duoc dem khi da nhan)
      if (vif.monitor_cb.HTRANS == NONSEQ && vif.monitor_cb.HREADY === 1'b1) begin
        int beats = burst_beats(vif.monitor_cb.HBURST);
        if (beats > 1) begin
          bit [31:0] end_addr = vif.monitor_cb.HADDR + (beats - 1) * (1 << vif.monitor_cb.HSIZE);
          if (!is_wrap(vif.monitor_cb.HBURST))
            check_rule("BURST_1KB_BOUNDARY", (vif.monitor_cb.HADDR[31:10] == end_addr[31:10]), "Burst crosses 1KB boundary");
          expected_beats = beats - 1;
        end else begin
          expected_beats = 0;
        end
      end else if (vif.monitor_cb.HTRANS == SEQ && vif.monitor_cb.HREADY === 1'b1) begin
        if (expected_beats > 0) expected_beats--;
        else if (vif.monitor_cb.HBURST != INCR)
          check_rule("BURST_LENGTH", 1'b0, "SEQ transfer exceeds specified burst length");
      end

      // 4. Theo doi burst tren address phase duoc nhan
      if (vif.monitor_cb.HREADY === 1'b1) track_burst();

      // 5. Kiem tra data phase
      check_data_phase();

      // HREADY timeout (chinh sach liveness cua VIP)
      if (!vif.monitor_cb.HREADY) begin
        hready_wait_cnt++;
        if (hready_wait_cnt == cfg.hready_timeout) check_rule("HREADY_TIMEOUT", 1'b0, "HREADY timeout limit reached");
      end else begin
        hready_wait_cnt = 0;
      end

      // 6. Address/control phai on dinh khi transfer truoc bi keo dai
      //    Ngoai le (IHI 0033 3.6.1, 5.1.3):
      //    - dang tra ERROR: master duoc huy (HTRANS -> IDLE)
      //    - IDLE dang cho co the doi thanh NONSEQ (sau do phai giu)
      //    - BUSY dang cho co the doi thanh SEQ; trong burst INCR khong dinh
      //      do dai thi BUSY doi sang loai transfer nao cung duoc
      //    Tren bus cua mot slave trong he nhieu slave, HREADY la HREADY chung
      //    con HRESP la cua rieng slave nay: rule chi ap dung khi data phase
      //    la transfer cua slave nay (NONSEQ/SEQ co HSEL); neu khong thi ERROR
      //    cua slave khac, cai cho phep master huy, khong thay duoc o day
      if (!prev_hready && !prev_hresp && saved_htrans != IDLE && dp_active && dp_sel) begin
        bit busy_change = (saved_htrans == BUSY) &&
                          (vif.monitor_cb.HTRANS == SEQ || saved_hburst == INCR) &&
                          (vif.monitor_cb.HTRANS != BUSY);
        if (!busy_change) begin
          check_rule("ADDR_STABLE", vif.monitor_cb.HADDR === saved_haddr, "HADDR changed when HREADY low");
          check_rule("CTRL_STABLE", vif.monitor_cb.HTRANS === saved_htrans, "HTRANS changed when HREADY low");
          check_rule("CTRL_STABLE", vif.monitor_cb.HSIZE === saved_hsize, "HSIZE changed when HREADY low");
          check_rule("CTRL_STABLE", vif.monitor_cb.HBURST === saved_hburst, "HBURST changed when HREADY low");
          check_rule("CTRL_STABLE", vif.monitor_cb.HWRITE === saved_hwrite, "HWRITE changed when HREADY low");
          check_rule("CTRL_STABLE_HPROT", vif.monitor_cb.HPROT === saved_hprot, "HPROT changed when HREADY low");
          // HMASTLOCK co timing giong tin hieu address va control (IHI 0033A 2.2)
          check_rule("CTRL_STABLE_HMASTLOCK", vif.monitor_cb.HMASTLOCK === saved_hlock, "HMASTLOCK changed when HREADY low");
        end else if (vif.monitor_cb.HTRANS == SEQ) begin
          // BUSY da dua ra beat tiep theo: chi HTRANS duoc doi
          check_rule("ADDR_STABLE", vif.monitor_cb.HADDR === saved_haddr, "HADDR changed on BUSY->SEQ while HREADY low");
        end
      end

      // Luu trang thai (dat lai sau khi huy do ERROR, IDLE->NONSEQ hoac BUSY doi)
      if (prev_hready || prev_hresp || saved_htrans == IDLE || saved_htrans == BUSY) begin
        saved_haddr  = vif.monitor_cb.HADDR;
        saved_htrans = vif.monitor_cb.HTRANS;
        saved_hsize  = vif.monitor_cb.HSIZE;
        saved_hburst = vif.monitor_cb.HBURST;
        saved_hwrite = vif.monitor_cb.HWRITE;
        saved_hprot  = vif.monitor_cb.HPROT;
        saved_hlock  = vif.monitor_cb.HMASTLOCK;
      end

      prev_htrans = vif.monitor_cb.HTRANS;
      prev_hready = vif.monitor_cb.HREADY;
      prev_hresp  = vif.monitor_cb.HRESP;
    end
  endtask

  // Goi o cac mau co HREADY=1: address phase tren bus duoc nhan
  virtual function void track_burst();
    bit [1:0]  t = vif.monitor_cb.HTRANS;
    bit [31:0] a = vif.monitor_cb.HADDR;

    if (vif.monitor_cb.HRESP === 1'b1) err_seen = 1;

    case (t)
      NONSEQ, IDLE: begin
        if (b_active && b_burst != INCR && b_left > 0 && !err_seen && !cfg.allow_burst_term)
          check_rule("BURST_EARLY_TERM", 1'b0,
                     $sformatf("Fixed-length burst terminated by %s with %0d beats left (only allowed after an ERROR response)",
                               t == IDLE ? "IDLE" : "NONSEQ", b_left));
        if (t == NONSEQ) begin
          if (last_lock === 1'b1 && vif.monitor_cb.HMASTLOCK === 1'b0)
            check_rec("HMASTLOCK_IDLE_AFTER", 1'b0, "Locked sequence should be followed by an IDLE transfer");
          b_active = (vif.monitor_cb.HBURST != SINGLE);
          b_burst  = vif.monitor_cb.HBURST;
          b_size   = vif.monitor_cb.HSIZE;
          b_write  = vif.monitor_cb.HWRITE;
          b_prot   = vif.monitor_cb.HPROT;
          b_lock   = vif.monitor_cb.HMASTLOCK;
          b_left   = burst_beats(b_burst) - 1;
          b_wrap_bytes = burst_beats(b_burst) * (1 << b_size);
          b_wrap_lo    = (b_wrap_bytes > 0) ? (a / b_wrap_bytes) * b_wrap_bytes : a;
          b_next   = next_beat(a);
          err_seen = 0;
          last_lock = vif.monitor_cb.HMASTLOCK;
        end else begin
          b_active = 0;
          // IDLE voi HMASTLOCK THAP ket thuc chuoi locked (IDLE nam trong chuoi
          // locked thi van giu HMASTLOCK CAO)
          last_lock = vif.monitor_cb.HMASTLOCK;
          last_lock = 1'b0;
        end
      end
      SEQ, BUSY: begin
        if (!b_active) begin
          check_rule(t == SEQ ? "HTRANS_SEQ_OUTSIDE_BURST" : "HTRANS_BUSY_OUTSIDE_BURST", 1'b0,
                     $sformatf("%s transfer without an active burst (after IDLE or a SINGLE transfer)", t == SEQ ? "SEQ" : "BUSY"));
          return;
        end
        if (t == BUSY && b_burst != INCR && b_left == 0)
          check_rule("BURST_BUSY_AFTER_LAST", 1'b0, "BUSY after the last beat of a fixed-length burst");
        check_rule("BURST_HSIZE_CONST", vif.monitor_cb.HSIZE == b_size, "HSIZE changed inside a burst");
        check_rule("BURST_HWRITE_CONST", vif.monitor_cb.HWRITE == b_write, "HWRITE changed inside a burst");
        check_rule("BURST_HBURST_CONST", vif.monitor_cb.HBURST == b_burst, "HBURST changed inside a burst");
        // IHI 0033A 3.7: HPROT phai giu nguyen trong ca burst (bat buoc)
        check_rule("BURST_HPROT_CONST", vif.monitor_cb.HPROT == b_prot, "HPROT changed within a burst");
        check_rec("BURST_HMASTLOCK_CONST", vif.monitor_cb.HMASTLOCK === b_lock, "HMASTLOCK should be the same for all beats of a burst");
        check_rule("BURST_ADDR_SEQ", a == b_next,
                   $sformatf("%s address 0x%08h, expected next beat address 0x%08h", t == SEQ ? "SEQ" : "BUSY", a, b_next));
        if (t == SEQ) begin
          if (b_burst == INCR && b_next[31:10] != (b_next - (1 << b_size)) >> 10)
            check_rule("BURST_1KB_BOUNDARY", 1'b0, "Undefined-length INCR burst crosses a 1KB boundary");
          b_next = next_beat(a);
          if (b_burst != INCR && b_left > 0) b_left--;
          last_lock = vif.monitor_cb.HMASTLOCK;
        end
      end
    endcase
  endfunction

  // Rule cua data phase. Data phase cua transfer duoc nhan o mau k
  // keo dai tu mau k+1 .. j, voi j la mau dau tien co HREADY=1.
  virtual function void check_data_phase();
    logic hready = vif.monitor_cb.HREADY;
    logic [1023:0] m;
    logic [1023:0] wd = vif.monitor_cb.HWDATA;   // mo rong bit 0 len do rong toi da
    logic [1023:0] rd = vif.monitor_cb.HRDATA;

    // IDLE / BUSY: slave dang chon tra OKAY khong wait
    if (dp_idle_busy)
      check_rule("IDLE_BUSY_ZERO_WAIT", vif.monitor_cb.slave_ready === 1'b1 && vif.monitor_cb.HRESP === 1'b0,
                 "IDLE/BUSY transfer must get a zero wait state OKAY response");

    if (dp_active) begin
      m = lane_mask(dp_addr, dp_size);
      // HWDATA giu nguyen khi data phase ghi dang cho
      if (dp_write && dp_waited)
        check_rule("HWDATA_STABLE", ((wd ^ dp_hwdata) & m) == 0,
                   "HWDATA changed while the write data phase was waited (HREADY low)");
      if (hready === 1'b1) begin
        if (dp_write)
          check_rule("NO_X_HWDATA", !$isunknown(wd & m),
                     $sformatf("HWDATA has X/Z on the active byte lanes (addr 0x%08h)", dp_addr));
        else if (vif.monitor_cb.HRESP === 1'b0)
          check_rule("NO_X_HRDATA", !$isunknown(rd & m),
                     $sformatf("HRDATA has X/Z on the active byte lanes (addr 0x%08h)", dp_addr));
      end
      dp_waited = (hready !== 1'b1);
      dp_hwdata = wd;
      // IHI 0033A 5.1.2: khuyen nghi khong qua 16 wait state moi transfer
      if (hready !== 1'b1 && dp_sel && ++dp_wait_cnt == cfg.max_wait_rec + 1)
        check_rec("HREADY_MAX_WAIT", 1'b0, $sformatf("More than %0d wait states for the transfer to 0x%08h", cfg.max_wait_rec, dp_addr));
    end

    // Bat dau data phase tiep theo khi address phase hien tai duoc nhan
    if (hready === 1'b1) begin
      dp_active    = vif.monitor_cb.HTRANS[1] === 1'b1;
      dp_sel       = vif.monitor_cb.HSEL !== 1'b0;
      dp_idle_busy = vif.monitor_cb.HTRANS[1] === 1'b0 && vif.monitor_cb.HSEL !== 1'b0;
      dp_write     = vif.monitor_cb.HWRITE;
      dp_addr      = vif.monitor_cb.HADDR;
      dp_size      = vif.monitor_cb.HSIZE;
      dp_waited    = 0;
      dp_wait_cnt  = 0;
    end else begin
      dp_idle_busy = 0;   // chi kiem tra trong chu ky data phase duy nhat cua no
    end
  endfunction

  virtual task check_no_x_signals();
    check_rule("NO_X_HTRANS", !$isunknown(vif.monitor_cb.HTRANS), "HTRANS has unknown value");
    if (cfg.chk_no_x_hresp)
      check_rule("NO_X_HRESP", !$isunknown(vif.monitor_cb.HRESP), "HRESP has unknown value");
    if (vif.monitor_cb.HTRANS !== IDLE) begin
      check_rule("NO_X_ADDR", !$isunknown(vif.monitor_cb.HADDR), "HADDR has unknown value");
      check_rule("NO_X_CTRL", !$isunknown({vif.monitor_cb.HWRITE, vif.monitor_cb.HSIZE, vif.monitor_cb.HBURST}),
                 "HWRITE/HSIZE/HBURST has unknown value");
      check_rule("NO_X_HPROT", !$isunknown(vif.monitor_cb.HPROT), "HPROT has unknown value");
      // HMASTLOCK la tuy chon: HMASTLOCK de ho (Z) thi khong bao, X thi bao
      check_rule("NO_X_HMASTLOCK", vif.monitor_cb.HMASTLOCK !== 1'bx, "HMASTLOCK has unknown value");
    end
    // output cua decoder, lay mau cung transfer duoc nhan
    if (vif.monitor_cb.HTRANS[1] === 1'b1 && vif.monitor_cb.HREADY === 1'b1)
      check_rule("NO_X_HSEL", !$isunknown(vif.monitor_cb.HSEL), "HSEL has unknown value for an accepted transfer");
  endtask

  virtual task check_reset_values();
    int unsigned reset_edges = 0;   // so canh clock thay khi HRESETn THAP
    forever begin
      @(vif.monitor_cb);
      if (vif.HRESETn) reset_edges = 0;
      // gia tri reset kiem tra tu canh clock thu hai cua reset: thiet ke reset dong bo (hoac
      // driver dung clocking block) doi output o canh dau tien sau khi reset duoc bat
      else if (++reset_edges >= 2) begin
        // IHI 0033A 7.1.2: trong reset HTRANS la IDLE va cac tin hieu address va control
        // o muc hop le
        check_rule("RESET_VALUES_HTRANS", vif.monitor_cb.HTRANS === IDLE, "HTRANS must be IDLE during reset");
        if (cfg.chk_reset_ctrl)
          check_rule("RESET_VALUES_CTRL", !$isunknown({vif.monitor_cb.HADDR, vif.monitor_cb.HWRITE, vif.monitor_cb.HSIZE,
                                                       vif.monitor_cb.HBURST, vif.monitor_cb.HPROT}) && vif.monitor_cb.HMASTLOCK !== 1'bx,
                     "Address/control signals not at valid levels during reset");
        if (cfg.chk_reset_hready)
          check_rule("RESET_VALUES_HREADY", vif.monitor_cb.HREADY !== 1'b0, "HREADY (slave HREADYOUT) must be HIGH during reset");
        check_rec("RESET_VALUES_HRESP", vif.monitor_cb.HRESP !== 1'b1, "HRESP should be OKAY during reset");
      end
    end
  endtask

  // ERROR phai dung 2 chu ky
  virtual task check_error_response();
    forever begin
      @(vif.monitor_cb);
      if (vif.HRESETn && vif.monitor_cb.HRESP == 1'b1) begin
        // Chu ky dau: HREADY phai bang 0
        check_rule("ERROR_CYCLE1", vif.monitor_cb.HREADY == 1'b0, "First cycle of ERROR response HREADY must be 0");
        // Neu response da xong trong 1 chu ky thi khong con chu ky thu hai
        // de kiem tra (tranh bao cung mot loi ba lan)
        if (vif.monitor_cb.HREADY == 1'b1) continue;
        err_htrans = vif.monitor_cb.HTRANS;
        err_haddr  = vif.monitor_cb.HADDR;
        @(vif.monitor_cb);
        // Chu ky thu hai: HREADY phai bang 1, HRESP phai bang 1
        check_rule("ERROR_CYCLE2_READY", vif.monitor_cb.HREADY == 1'b1, "Second cycle of ERROR response HREADY must be 1");
        check_rule("ERROR_CYCLE2_RESP", vif.monitor_cb.HRESP == 1'b1, "Second cycle of ERROR response HRESP must be 1");
        // IHI 0033 5.1.3: master duoc huy (lai IDLE) hoac tiep tuc burst;
        // tiep tuc nghia la address phase dang cho phai giu nguyen.
        check_rule("ERROR_CYCLE2_HTRANS", vif.monitor_cb.HTRANS == IDLE ||
                   (vif.monitor_cb.HTRANS == err_htrans && vif.monitor_cb.HADDR == err_haddr),
                   "Second cycle of ERROR response: HTRANS must be IDLE or the pending transfer held");
      end
    end
  endtask

  function bit strict_mode();
    bit s;
    if ($test$plusargs("VIP_STRICT")) return 1;
    if (uvm_config_db#(bit)::get(null, "*", "vip_strict", s)) return s;
    return cfg.strict_rec;
  endfunction

  virtual function void check_rule(string rule_name, bit condition, string message);
    check_count++;
    if (!condition) begin
      error_count++;
      if (!rule_errors.exists(rule_name)) rule_errors[rule_name] = 0;
      rule_errors[rule_name]++;
      `uvm_error("AHB_PROTOCOL_CHECK", $sformatf("[%s] %s (error #%0d)", rule_name, message, rule_errors[rule_name]))
    end
  endfunction

  // Rule muc khuyen nghi: chi warning, tru khi bat strict mode
  virtual function void check_rec(string rule_name, bit condition, string message);
    if (condition) return;
    if (strict_mode()) begin
      check_rule(rule_name, 1'b0, message);
      return;
    end
    warn_count++;
    if (!rule_warnings.exists(rule_name)) rule_warnings[rule_name] = 0;
    rule_warnings[rule_name]++;
    if (rule_warnings[rule_name] <= 5)
      `uvm_warning("AHB_PROTOCOL_CHECK", $sformatf("[%s] %s (recommendation; error with +VIP_STRICT)", rule_name, message))
  endfunction

  // So lan bao cua mot rule (ca loi va warning khuyen nghi)
  function int unsigned rule_count(string rule_name);
    return (rule_errors.exists(rule_name) ? rule_errors[rule_name] : 0) +
           (rule_warnings.exists(rule_name) ? rule_warnings[rule_name] : 0);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    foreach (rule_warnings[name])
      `uvm_info(get_type_name(), $sformatf("  Recommendation [%s]: %0d occurrences", name, rule_warnings[name]), UVM_LOW)
    if (error_count > 0) `uvm_error(get_type_name(), $sformatf("AHB Protocol Check FAILED: %0d violations / %0d checks", error_count, check_count))
    else `uvm_info(get_type_name(), $sformatf("AHB Protocol Check PASSED: %0d checks, 0 violations", check_count), UVM_NONE)
  endfunction

endclass

`endif
