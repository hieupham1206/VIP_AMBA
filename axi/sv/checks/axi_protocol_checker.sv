`ifndef AXI_PROTOCOL_CHECKER_SV
`define AXI_PROTOCOL_CHECKER_SV

// Protocol checker AXI4 / AXI4-Lite (ARM IHI 0022E)
// Mot process xet ca nam kenh o moi canh ACLK, nen cac rang buoc
// giua kenh (B sau AW va beat W cuoi, R sau AR) chi so voi cac
// handshake o chu ky truoc.
//   - reset: VALID thap trong reset va o canh dau tien sau reset
//   - X/Z: VALID/READY moi luc, payload khi co VALID (du lieu tren lane dang dung)
//   - handshake: VALID phai giu va payload on dinh toi khi co READY
//   - dia chi/burst: 4KB, WRAP, FIXED, size, ma reserved, AxCACHE,
//     AxLOCK, rang buoc exclusive, han che cua AXI4-Lite
//   - du lieu ghi: vi tri WLAST, WSTRB chi tren byte lane dang dung
//   - response: khop BID/RID, vi tri RLAST, EXOKAY chi cho exclusive
//   - chuoi exclusive: lenh ghi khop voi lenh doc exclusive da xong (dia chi,
//     size, do dai, tin hieu dieu khien), khong EXOKAY sau mot lenh ghi xung dot
//     hoac sau lenh doc exclusive duoc tra OKAY
//   - AxREGION khong doi trong mot vung 4KB
//   - cuoi mo phong: khong con lenh ghi, doc hay du lieu ghi nao do dang
// Rule muc khuyen nghi dung check_rec(): mac dinh UVM_WARNING,
// UVM_ERROR khi bat strict mode (+VIP_STRICT).
class axi_protocol_checker extends uvm_component;
  `uvm_component_utils(axi_protocol_checker)

  virtual axi_if vif;
  axi_agent_cfg     cfg;

  int unsigned error_count = 0;
  int unsigned warn_count  = 0;
  int unsigned check_count = 0;
  int unsigned rule_errors[string];
  int unsigned rule_warnings[string];

  typedef struct {
    bit [AXI_MAX_ID_WIDTH-1:0] id;
    bit [31:0] addr;
    bit [7:0]  len;
    bit [2:0]  size;
    bit [1:0]  burst;
    bit        lock;
    int        beat;      // chi so beat tiep theo
    bit        excl_rd;   // ghi exclusive: truoc do co lenh doc exclusive khop
    longint unsigned t0;  // chu ky handshake dia chi
    bit        late;      // da bao *_RESP_TIMEOUT
    int unsigned sn;      // so thu tu cua lenh ghi (noi AW, W va B cua no)
    bit [3:0]  cache;
    bit [2:0]  prot;
    bit        excl_conflict;  // ghi exclusive: co lenh ghi chong vung cua ID khac xong sau lenh doc
    bit        excl_rd_okay;   // ghi exclusive: lenh doc exclusive cua no bi tra OKAY (khong ho tro exclusive)
  } txn_t;
  typedef bit [127:0] strb_q_t[$];

  // anh chup payload dang cho handshake
  bit aw_waiting, ar_waiting, w_waiting, b_waiting, r_waiting;
  logic [AXI_MAX_ID_WIDTH-1:0] s_awid, s_arid, s_bid, s_rid;
  logic [31:0] s_awaddr, s_araddr;
  logic [7:0]  s_awlen, s_arlen;
  logic [2:0]  s_awsize, s_arsize, s_awprot, s_arprot;
  logic [1:0]  s_awburst, s_arburst, s_bresp, s_rresp;
  logic        s_awlock, s_arlock;
  logic [3:0]  s_awcache, s_arcache, s_awqos, s_arqos, s_awregion, s_arregion;
  logic [1023:0] s_wdata, s_rdata;
  logic [127:0]  s_wstrb;
  logic        s_wlast, s_rlast;
  logic [7:0]  s_awuser, s_aruser, s_wuser, s_buser, s_ruser;

  // theo doi transaction
  txn_t aw_w_q[$];            // AW da nhan, du lieu W chua du (theo thu tu AW)
  int   w_early_q[$];         // cac burst W xong truoc AW cua chung (so beat - 1)
  int   w_beats = 0;          // so beat cua burst W hien tai
  bit   w_sync_lost = 0;      // lien ket W/AW bi hong do loi WLAST da bao
  txn_t aw_b_q[int][$];       // theo ID: cac lenh ghi dang doi response B
  txn_t ar_q[int][$];         // theo ID: cac lenh doc dang doi du lieu R
  txn_t excl_rd[int];         // theo ID: lenh doc exclusive gan nhat
  bit   excl_rd_done[int];    // theo ID: lenh doc do da xong (RLAST)
  longint unsigned excl_rd_done_cyc[int];  // theo ID: chu ky cua beat cuoi
  bit   excl_rd_okay[int];    // theo ID: co beat cua lenh doc do bi tra OKAY thay vi EXOKAY
  bit   excl_broken[int];     // theo ID: co lenh ghi chong vung cua ID khac xong ke tu lenh doc
  bit   w_done_sn[int];       // cac lenh ghi (theo so thu tu) co beat W cuoi da duoc nhan
  int unsigned wr_sn = 0;
  strb_q_t w_pend_strb;       // strobe cua cac beat W duoc nhan khi chua co AW nao doi du lieu
  strb_q_t w_early_strb[$];   // strobe cua cac burst W xong truoc AW cua chung
  bit [3:0] region_of_page[int];   // AxREGION da thay o moi trang 4KB
  logic [127:0] prev_wstrb;
  bit   stalled;              // da bao handshake timeout ke tu lan reset gan nhat
  int unsigned aw_hs = 0, wlast_hs = 0, b_hs = 0, ar_hs = 0, rlast_hs = 0;

  // reset / timeout
  bit prev_reset = 1;
  int unsigned reset_edges = 0;   // so canh clock thay khi ARESETn THAP
  int aw_wait_cnt, w_wait_cnt, b_wait_cnt, ar_wait_cnt, r_wait_cnt;
  longint unsigned cyc = 0;       // so canh clock ngoai reset

  bit is_lite_mode;

  function new(string name = "axi_protocol_checker", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "axi_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
    is_lite_mode = (cfg.protocol == AXI4_LITE);
  endfunction

  // Rule cau hinh: bus du lieu AXI4-Lite 32 hoac 64 bit (B1.1)
  virtual function void start_of_simulation_phase(uvm_phase phase);
    super.start_of_simulation_phase(phase);
    if (is_lite_mode)
      check_rule("LITE_DATA_WIDTH", cfg.data_width inside {32, 64},
                 $sformatf("AXI4-Lite data bus of %0d bits: must be 32 or 64 bits", cfg.data_width));
  endfunction

  // Cuoi mo phong: moi dia chi da nhan deu phai xong (A3.3; A3.4.1, khong ket thuc
  // som). Khong kiem tra sau handshake timeout (bus da ket va loi do
  // da duoc bao) hoac khi bus dang reset.
  virtual function void check_phase(uvm_phase phase);
    int nw, nb, nr;
    super.check_phase(phase);
    if (!cfg.chk_eos || stalled || vif.aresetn !== 1'b1) return;
    nw = aw_w_q.size() + w_early_q.size() + ((w_beats > 0) ? 1 : 0);
    nb = 0; nr = 0;
    foreach (aw_b_q[id, i]) if (!aw_b_q[id][i].late && w_done_sn.exists(aw_b_q[id][i].sn)) nb++;
    foreach (ar_q[id, i]) if (!ar_q[id][i].late) nr++;
    check_rule("EOS_WDATA_OUTSTANDING", nw == 0, $sformatf("%0d write bursts without their complete write data or address at the end of the simulation", nw));
    check_rule("EOS_WRITE_OUTSTANDING", nb == 0, $sformatf("%0d writes without a write response at the end of the simulation", nb));
    check_rule("EOS_READ_OUTSTANDING",  nr == 0, $sformatf("%0d reads without their last read data at the end of the simulation", nr));
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      @(vif.monitor_cb);
      if (vif.aresetn !== 1'b1) begin
        // gia tri reset kiem tra tu canh clock thu hai cua reset: thiet ke reset dong bo (hoac
        // driver dung clocking block) doi output o canh dau tien sau khi reset duoc bat
        if (++reset_edges >= 2) check_reset();
        prev_reset = 1;
        continue;
      end
      reset_edges = 0;
      if (prev_reset) begin
        // A3.1.2: VALID chi duoc len o canh sau khi ARESETn da CAO
        check_rule("RESET_EXIT_VALID", vif.monitor_cb.awvalid !== 1'b1 && vif.monitor_cb.wvalid !== 1'b1 && vif.monitor_cb.arvalid !== 1'b1 &&
                   vif.monitor_cb.bvalid !== 1'b1 && vif.monitor_cb.rvalid !== 1'b1,
                   "A VALID signal is HIGH at the first clock edge after reset");
        clear_state();
        prev_reset = 0;
        continue;
      end
      check_x();
      check_dependencies();   // dung so handshake cua cac chu ky truoc
      monitor_aw();
      monitor_w();
      monitor_ar();
      monitor_b();
      monitor_r();
      check_resp_timeout();
      cyc++;
    end
  endtask

  // Liveness (chinh sach cua VIP, cfg.resp_timeout, 0 = tat): lenh ghi da nhan tren AW
  // phai co response B, lenh doc da nhan tren AR phai co beat R cuoi, trong vong
  // resp_timeout chu ky (interconnect, bridge hoac slave bi ket)
  function void check_resp_timeout();
    if (cfg.resp_timeout == 0) return;
    foreach (aw_b_q[id])
      if (aw_b_q[id].size() > 0 && !aw_b_q[id][0].late && cyc - aw_b_q[id][0].t0 >= cfg.resp_timeout) begin
        aw_b_q[id][0].late = 1;
        check_rule("B_RESP_TIMEOUT", 1'b0, $sformatf("Write ID=%0d addr=0x%08h: no B response %0d cycles after AW",
                                                    id, aw_b_q[id][0].addr, cfg.resp_timeout));
      end
    foreach (ar_q[id])
      if (ar_q[id].size() > 0 && !ar_q[id][0].late && cyc - ar_q[id][0].t0 >= cfg.resp_timeout) begin
        ar_q[id][0].late = 1;
        check_rule("R_RESP_TIMEOUT", 1'b0, $sformatf("Read ID=%0d addr=0x%08h: last R beat not received %0d cycles after AR",
                                                    id, ar_q[id][0].addr, cfg.resp_timeout));
      end
  endfunction

  function void clear_state();
    aw_waiting = 0; ar_waiting = 0; w_waiting = 0; b_waiting = 0; r_waiting = 0;
    aw_w_q.delete(); w_early_q.delete(); aw_b_q.delete(); ar_q.delete();
    excl_rd.delete(); excl_rd_done.delete(); excl_rd_done_cyc.delete(); excl_rd_okay.delete(); excl_broken.delete();
    w_done_sn.delete(); w_pend_strb.delete(); w_early_strb.delete(); region_of_page.delete();
    stalled = 0;
    w_beats = 0;
    w_sync_lost = 0;
    aw_hs = 0; wlast_hs = 0; b_hs = 0; ar_hs = 0; rlast_hs = 0;
  endfunction

  // Reset
  function void check_reset();
    check_rule("AXI_ERRM_AWVALID_RESET", vif.monitor_cb.awvalid !== 1'b1, "AWVALID must be LOW during reset");
    check_rule("AXI_ERRM_ARVALID_RESET", vif.monitor_cb.arvalid !== 1'b1, "ARVALID must be LOW during reset");
    check_rule("AXI_ERRM_WVALID_RESET",  vif.monitor_cb.wvalid  !== 1'b1, "WVALID must be LOW during reset");
    check_rule("AXI_ERRS_RVALID_RESET",  vif.monitor_cb.rvalid  !== 1'b1, "RVALID must be LOW during reset");
    check_rule("AXI_ERRS_BVALID_RESET",  vif.monitor_cb.bvalid  !== 1'b1, "BVALID must be LOW during reset");
  endfunction

  // Ham tien ich: ID, dia chi beat va byte lane
  function bit id_unknown(logic [AXI_MAX_ID_WIDTH-1:0] id);
    for (int i = 0; i < cfg.id_width && i < AXI_MAX_ID_WIDTH; i++)
      if ($isunknown(id[i])) return 1;
    return 0;
  endfunction

  function bit [31:0] beat_addr(txn_t t, int n);
    int unsigned nb = 1 << t.size;
    bit [31:0] aligned = (t.addr / nb) * nb;
    case (t.burst)
      2'b00: return t.addr;                                  // FIXED
      2'b10: begin                                           // WRAP
        int unsigned wb = nb * (t.len + 1);
        bit [31:0] lo = (t.addr / wb) * wb;
        return lo + ((t.addr - lo + n * nb) % wb);   // khong tran o dinh bo nho
      end
      default: return (n == 0) ? t.addr : aligned + n * nb;  // INCR
    endcase
  endfunction

  // Byte lane (moi byte mot bit) ma beat n cua transaction t dung
  function bit [127:0] beat_lanes(txn_t t, int n);
    int unsigned bus = cfg.data_width / 8;
    int unsigned nb  = 1 << t.size;
    bit [31:0] a   = beat_addr(t, n);
    int unsigned lo = a % bus;
    int unsigned hi = ((a / nb) * nb) % bus + nb - 1;
    bit [127:0] m = '0;
    for (int unsigned i = lo; i <= hi && i < 128; i++) m[i] = 1'b1;
    return m;
  endfunction

  function logic [1023:0] lanes_to_bits(bit [127:0] lanes);
    logic [1023:0] m = '0;
    for (int i = 0; i < 128; i++) if (lanes[i]) m[i * 8 +: 8] = 8'hFF;
    return m;
  endfunction

  function bit pow2(int unsigned v);
    return v != 0 && (v & (v - 1)) == 0;
  endfunction

  // Kiem tra X/Z
  function void check_x();
    check_no_x("awvalid", vif.monitor_cb.awvalid);
    check_no_x("wvalid",  vif.monitor_cb.wvalid);
    check_no_x("arvalid", vif.monitor_cb.arvalid);
    check_rule("NO_X_SLAVE_VALID", !$isunknown({vif.monitor_cb.bvalid, vif.monitor_cb.rvalid}), "BVALID/RVALID has unknown X/Z value");
    check_rule("NO_X_READY", !$isunknown({vif.monitor_cb.awready, vif.monitor_cb.wready, vif.monitor_cb.bready, vif.monitor_cb.arready, vif.monitor_cb.rready}),
               "A READY signal has unknown X/Z value");
    if (vif.monitor_cb.awvalid === 1'b1) begin
      check_rule("NO_X_AW_PAYLOAD", !$isunknown({vif.monitor_cb.awaddr, vif.monitor_cb.awlen, vif.monitor_cb.awsize, vif.monitor_cb.awburst}),
                 "AWADDR/AWLEN/AWSIZE/AWBURST has X/Z while AWVALID");
      if (cfg.chk_x_attr)
        check_rule("NO_X_AW_ATTR", !id_unknown(vif.monitor_cb.awid) && !$isunknown({vif.monitor_cb.awlock, vif.monitor_cb.awcache, vif.monitor_cb.awprot, vif.monitor_cb.awqos, vif.monitor_cb.awregion}),
                   "AWID/AWLOCK/AWCACHE/AWPROT/AWQOS/AWREGION has X/Z while AWVALID");
    end
    if (vif.monitor_cb.arvalid === 1'b1) begin
      check_rule("NO_X_AR_PAYLOAD", !$isunknown({vif.monitor_cb.araddr, vif.monitor_cb.arlen, vif.monitor_cb.arsize, vif.monitor_cb.arburst}),
                 "ARADDR/ARLEN/ARSIZE/ARBURST has X/Z while ARVALID");
      if (cfg.chk_x_attr)
        check_rule("NO_X_AR_ATTR", !id_unknown(vif.monitor_cb.arid) && !$isunknown({vif.monitor_cb.arlock, vif.monitor_cb.arcache, vif.monitor_cb.arprot, vif.monitor_cb.arqos, vif.monitor_cb.arregion}),
                   "ARID/ARLOCK/ARCACHE/ARPROT/ARQOS/ARREGION has X/Z while ARVALID");
    end
    if (vif.monitor_cb.wvalid === 1'b1) begin
      logic [1023:0] wd = vif.monitor_cb.wdata;
      logic [127:0]  ws = vif.monitor_cb.wstrb;
      check_rule("NO_X_WSTRB", !$isunknown(vif.monitor_cb.wstrb), "WSTRB has X/Z while WVALID");
      check_rule("NO_X_WLAST", !$isunknown(vif.monitor_cb.wlast), "WLAST has X/Z while WVALID");
      if (!$isunknown(vif.monitor_cb.wstrb))
        check_rule("NO_X_WDATA", !$isunknown(wd & lanes_to_bits(ws)), "WDATA has X/Z on a strobed byte lane");
    end
    if (vif.monitor_cb.bvalid === 1'b1) begin
      check_rule("NO_X_BRESP", !$isunknown(vif.monitor_cb.bresp), "BRESP has X/Z while BVALID");
      check_rule("NO_X_BID", !id_unknown(vif.monitor_cb.bid), "BID has X/Z while BVALID");
    end
    if (vif.monitor_cb.rvalid === 1'b1) begin
      check_rule("NO_X_RRESP", !$isunknown(vif.monitor_cb.rresp), "RRESP has X/Z while RVALID");
      check_rule("NO_X_RLAST", !$isunknown(vif.monitor_cb.rlast), "RLAST has X/Z while RVALID");
      check_rule("NO_X_RID", !id_unknown(vif.monitor_cb.rid), "RID has X/Z while RVALID");
    end
  endfunction

  // Rang buoc giua cac kenh (A3.3): xet truoc cac handshake cua chu ky nay
  // Handshake ngay trong chu ky nay khong thoa man rang buoc: A3.3.1 yeu cau
  // slave doi handshake roi moi bat BVALID/RVALID. Truong hop cung chu ky
  // co ten rule rieng (*_SAME_CYCLE_*) de report phan biet duoc no voi
  // response hoan toan khong co handshake.
  function void check_dependencies();
    bit aw_now = vif.monitor_cb.awvalid === 1'b1 && vif.monitor_cb.awready === 1'b1;
    bit wl_now = vif.monitor_cb.wvalid === 1'b1 && vif.monitor_cb.wready === 1'b1 && vif.monitor_cb.wlast === 1'b1;
    bit ar_now = vif.monitor_cb.arvalid === 1'b1 && vif.monitor_cb.arready === 1'b1;
    if (vif.monitor_cb.bvalid === 1'b1 && !b_waiting) begin
      if (aw_hs <= b_hs) begin
        if (aw_now) check_rule("B_SAME_CYCLE_AW", 1'b0, "BVALID asserted in the same cycle as the write address handshake");
        else check_rule("B_BEFORE_AW", 1'b0, "BVALID asserted before the write address handshake of that transaction");
      end
      if (wlast_hs <= b_hs) begin
        if (wl_now) check_rule("B_SAME_CYCLE_WLAST", 1'b0, "BVALID asserted in the same cycle as the last write data handshake");
        else check_rule("B_BEFORE_WLAST", 1'b0, "BVALID asserted before the last write data beat (WLAST) was accepted");
      end else begin
        // A3.3: response di sau transfer ghi cuoi cua lenh ghi ma no thuoc ve;
        // khi co nhieu lenh ghi outstanding: la lenh ghi cu nhat cua BID nay
        int id = cfg.mask_id(vif.monitor_cb.bid);
        if (aw_b_q.exists(id) && aw_b_q[id].size() > 0 && !w_done_sn.exists(aw_b_q[id][0].sn)) begin
          if (wl_now && aw_w_q.size() > 0 && aw_w_q[0].sn == aw_b_q[id][0].sn)
            check_rule("B_SAME_CYCLE_WLAST", 1'b0, "BVALID asserted in the same cycle as the last write data handshake of its write");
          else
            check_rule("B_BEFORE_WLAST", 1'b0, $sformatf("BVALID for BID=%0d before the last write data beat of that write (addr 0x%08h)",
                                                        id, aw_b_q[id][0].addr));
        end
      end
    end
    if (vif.monitor_cb.rvalid === 1'b1 && !r_waiting && ar_hs <= rlast_hs) begin
      if (ar_now) check_rule("R_SAME_CYCLE_AR", 1'b0, "RVALID asserted in the same cycle as the read address handshake");
      else check_rule("R_BEFORE_AR", 1'b0, "RVALID asserted with no outstanding read address handshake");
    end
  endfunction

  // Kenh AW
  function void monitor_aw();
    if (aw_waiting) begin
      aw_wait_cnt++;
      if (aw_wait_cnt == cfg.handshake_timeout) begin stalled = 1; check_rule("AW_TIMEOUT", 1'b0, "AWREADY timeout limit reached"); end
      check_rule("AW_STABLE",        vif.monitor_cb.awvalid === 1'b1,      "AWVALID dropped before AWREADY");
      if (vif.monitor_cb.awvalid === 1'b1) begin
        check_rule("AW_STABLE_ADDR",   vif.monitor_cb.awaddr === s_awaddr,   "AWADDR changed while waiting for AWREADY");
        check_rule("AW_STABLE_LEN",    vif.monitor_cb.awlen === s_awlen,     "AWLEN changed while waiting for AWREADY");
        check_rule("AW_STABLE_SIZE",   vif.monitor_cb.awsize === s_awsize,   "AWSIZE changed while waiting for AWREADY");
        check_rule("AW_STABLE_BURST",  vif.monitor_cb.awburst === s_awburst, "AWBURST changed while waiting for AWREADY");
        check_rule("AW_STABLE_ID",     vif.monitor_cb.awid === s_awid,       "AWID changed while waiting for AWREADY");
        check_rule("AW_STABLE_LOCK",   vif.monitor_cb.awlock === s_awlock,   "AWLOCK changed while waiting for AWREADY");
        check_rule("AW_STABLE_CACHE",  vif.monitor_cb.awcache === s_awcache, "AWCACHE changed while waiting for AWREADY");
        check_rule("AW_STABLE_PROT",   vif.monitor_cb.awprot === s_awprot,   "AWPROT changed while waiting for AWREADY");
        check_rule("AW_STABLE_QOS",    vif.monitor_cb.awqos === s_awqos,     "AWQOS changed while waiting for AWREADY");
        check_rule("AW_STABLE_REGION", vif.monitor_cb.awregion === s_awregion, "AWREGION changed while waiting for AWREADY");
        check_rule("AW_STABLE_USER",   8'(vif.monitor_cb.awuser) === s_awuser, "AWUSER changed while waiting for AWREADY");
      end else begin
        aw_waiting = 0;   // VALID bi ha: bao mot lan, theo doi lai tu dau
      end
    end else if (vif.monitor_cb.awvalid === 1'b1) begin
      check_addr_channel(1'b1, vif.monitor_cb.awaddr, vif.monitor_cb.awlen, vif.monitor_cb.awsize, vif.monitor_cb.awburst, vif.monitor_cb.awlock, vif.monitor_cb.awcache);
      if (vif.monitor_cb.awready !== 1'b1) begin
        aw_waiting = 1; aw_wait_cnt = 1;
        s_awid = vif.monitor_cb.awid; s_awaddr = vif.monitor_cb.awaddr; s_awlen = vif.monitor_cb.awlen; s_awsize = vif.monitor_cb.awsize;
        s_awburst = vif.monitor_cb.awburst; s_awlock = vif.monitor_cb.awlock; s_awcache = vif.monitor_cb.awcache; s_awprot = vif.monitor_cb.awprot;
        s_awqos = vif.monitor_cb.awqos; s_awregion = vif.monitor_cb.awregion; s_awuser = 8'(vif.monitor_cb.awuser);
      end
    end

    if (vif.monitor_cb.awvalid === 1'b1 && vif.monitor_cb.awready === 1'b1) begin
      txn_t t;
      aw_waiting = 0;
      aw_hs++;
      t.id = cfg.mask_id(vif.monitor_cb.awid); t.addr = vif.monitor_cb.awaddr; t.len = vif.monitor_cb.awlen; t.size = vif.monitor_cb.awsize;
      t.burst = vif.monitor_cb.awburst; t.lock = vif.monitor_cb.awlock === 1'b1; t.beat = 0; t.excl_rd = 0;
      t.t0 = cyc; t.late = 0;
      t.sn = ++wr_sn; t.cache = vif.monitor_cb.awcache; t.prot = vif.monitor_cb.awprot;
      t.excl_conflict = 0; t.excl_rd_okay = 0;
      check_region(vif.monitor_cb.awaddr, vif.monitor_cb.awregion, "AW");
      if (t.lock && !is_lite_mode) check_excl_write(t);
      aw_b_q[t.id].push_back(t);
      if (w_early_q.size() > 0) begin
        int prev_wlen = w_early_q.pop_front();
        strb_q_t sq = w_early_strb.pop_front();
        check_rule("WLAST_MATCH_AWLEN", vif.monitor_cb.awlen == prev_wlen,
                   $sformatf("AWLEN %0d does not match preceding W burst of %0d beats", vif.monitor_cb.awlen, prev_wlen + 1));
        foreach (sq[i]) if (i <= t.len) check_lanes(t, i, sq[i]);   // du lieu toi truoc dia chi cua no
        w_done_sn[t.sn] = 1;
      end else begin
        // cac beat cua burst nay duoc nhan truoc dia chi cua no
        foreach (w_pend_strb[i]) if (i <= t.len) check_lanes(t, i, w_pend_strb[i]);
        w_pend_strb.delete();
        aw_w_q.push_back(t);
      end
    end
  endfunction

  // AxREGION phai giu nguyen trong moi vung dia chi 4KB (A8.2.1)
  function void check_region(logic [31:0] addr, logic [3:0] region, string c);
    int page;
    if ($isunknown(region) || $isunknown(addr)) return;
    page = addr[31:12];
    if (region_of_page.exists(page))
      check_rule("AXREGION_4KB_CONST", region_of_page[page] == region,
                 $sformatf("%sREGION=%0d for 4KB page 0x%05h_000, earlier transactions used %0d", c, region, page, region_of_page[page]));
    else
      region_of_page[page] = region;
  endfunction

  // Khoang byte [lo, hi) ma transaction cham toi
  function void txn_range(txn_t t, output longint unsigned lo, output longint unsigned hi);
    int unsigned nb = 1 << t.size;
    longint unsigned a = (t.addr / nb) * nb;
    longint unsigned wb = nb * (t.len + 1);
    case (t.burst)
      2'b00:   begin lo = a; hi = a + nb; end
      2'b10:   begin lo = (t.addr / wb) * wb; hi = lo + wb; end
      default: begin lo = a; hi = a + wb; end
    endcase
  endfunction

  // WSTRB cua beat n cua lenh ghi t chi tren cac byte lane dang dung (A3.4.3)
  function void check_lanes(txn_t t, int n, bit [127:0] strb);
    bit [127:0] lanes = beat_lanes(t, n);
    check_rule("WSTRB_ACTIVE_LANES", (strb & ~lanes) == 0,
               $sformatf("WSTRB=0x%0h asserts bytes outside the active lanes 0x%0h of beat %0d (addr 0x%08h size %0d)",
                         strb, lanes, n, beat_addr(t, n), t.size));
  endfunction

  // Ghi exclusive: phai di sau mot lenh doc exclusive da xong co cung
  // ID, dia chi, size, do dai va tin hieu dieu khien (A7.2.4)
  function void check_excl_write(ref txn_t t);
    if (!excl_rd.exists(t.id)) return;     // khong co lenh doc: hop le, lenh ghi phai fail
    t.excl_rd = 1;
    t.excl_conflict = excl_broken[t.id];
    t.excl_rd_okay  = excl_rd_okay[t.id];
    check_rule("EXCL_WR_CTRL_MATCH", excl_rd[t.id].burst == t.burst && excl_rd[t.id].cache == t.cache && excl_rd[t.id].prot == t.prot,
               $sformatf("Exclusive write ID=%0d: BURST/CACHE/PROT %0d/%0h/%0h differ from its exclusive read %0d/%0h/%0h",
                         t.id, t.burst, t.cache, t.prot, excl_rd[t.id].burst, excl_rd[t.id].cache, excl_rd[t.id].prot));
    // A7.2.2: slave tra OKAY cho lenh doc exclusive la slave khong ho tro exclusive
    // access; khuyen nghi master khong thuc hien lenh ghi
    check_rec("EXCL_WR_AFTER_RD_OKAY", !t.excl_rd_okay || !excl_rd_done[t.id],
              $sformatf("Exclusive write ID=%0d issued although its exclusive read was answered OKAY", t.id));
    check_rule("EXCL_WR_BEFORE_RD_DONE", excl_rd_done[t.id],
               $sformatf("Exclusive write ID=%0d issued before the exclusive read completed", t.id));
    check_rule("EXCL_WR_MATCH", excl_rd[t.id].addr == t.addr && excl_rd[t.id].size == t.size && excl_rd[t.id].len == t.len,
               $sformatf("Exclusive write ID=%0d (addr 0x%08h size %0d len %0d) differs from its exclusive read (addr 0x%08h size %0d len %0d)",
                         t.id, t.addr, t.size, t.len, excl_rd[t.id].addr, excl_rd[t.id].size, excl_rd[t.id].len));
  endfunction

  // Rule ve thuoc tinh kenh dia chi dung chung cho AW va AR
  function void check_addr_channel(bit is_w, logic [31:0] addr, logic [7:0] len, logic [2:0] size,
                                   logic [1:0] burst, logic lock, logic [3:0] cache);
    string c = is_w ? "AW" : "AR";
    int unsigned total = (len + 1) * (1 << size);
    if (burst == 2'b01) begin
      bit [31:0] end_byte = (addr & 32'h00000FFF) + total - 1 - (addr % (1 << size));
      check_rule({c, "_4KB"}, end_byte < 32'h1000, {c, "ADDR + burst length crosses a 4KB boundary"});
    end
    if (burst == 2'b10) begin
      check_rule({c, "_WRAP_LEN"}, len inside {8'h01, 8'h03, 8'h07, 8'h0f}, {c, "BURST WRAP length must be 2, 4, 8 or 16"});
      check_rule({c, "_WRAP_ALIGN"}, (addr % (1 << size)) == 0, {c, "BURST WRAP address must be aligned to the size"});
    end
    if (burst == 2'b00)
      check_rule({c, "_FIXED_LEN"}, len <= 8'h0f, {c, "BURST FIXED length must not exceed 16 beats"});
    check_rule({c, "_SIZE_LIMIT"}, (8 << size) <= cfg.data_width, {c, "SIZE exceeds the data bus width"});
    check_rule({c, "_NO_RSVD_BURST"}, burst != 2'b11, {c, "BURST = 2'b11 is reserved"});
    // A4.4: Non-modifiable (AxCACHE[1]=0) thi cung phai Non-cacheable (AxCACHE[3:2]=00)
    // (gia tri khong xac dinh do NO_X_*_ATTR bao)
    if (!$isunknown(cache))
      check_rule({c, "_CACHE_RSVD"}, cache[1] == 1'b1 || cache[3:2] == 2'b00,
               $sformatf("%sCACHE=4'b%04b is a reserved encoding", c, cache));
    // AxLOCK cua AXI4 chi co mot bit (khong co transfer locked): 1 = exclusive access
    if (lock === 1'b1 && !is_lite_mode) begin
      check_rule({c, "_EXCL_LEN"}, len <= 8'h0f, "Exclusive access burst length must not exceed 16 beats");
      check_rule({c, "_EXCL_SIZE"}, pow2(total) && total <= 128,
                 $sformatf("Exclusive access of %0d bytes: must be a power of 2 up to 128 bytes", total));
      check_rule({c, "_EXCL_ALIGN"}, pow2(total) ? (addr % total) == 0 : 1'b1,
                 $sformatf("Exclusive access address 0x%08h not aligned to its %0d total bytes", addr, total));
      check_rec({c, "_EXCL_FIXED"}, burst != 2'b00, "Exclusive access should not use a FIXED burst");
      // A7.2.4: AxCACHE phai bao dam slave giam sat thay duoc truy cap, vi du khong Cacheable
      if (!$isunknown(cache))
        check_rule({c, "_EXCL_CACHEABLE"}, cache[3:2] == 2'b00,
                   $sformatf("Exclusive access with %sCACHE=4'b%04b (Cacheable)", c, cache));
    end
    if (is_lite_mode) begin
      check_rule({"LITE_", c, "_LEN"},   len == 0, {"AXI4-Lite: ", c, "LEN must be 0"});
      check_rule({"LITE_", c, "_SIZE"},  (8 << size) == cfg.data_width, {"AXI4-Lite: ", c, "SIZE must match the data width"});
      check_rule({"LITE_", c, "_BURST"}, burst == 2'b01, {"AXI4-Lite: ", c, "BURST must be INCR"});
      check_rule({"LITE_", c, "_LOCK"},  lock !== 1'b1, {"AXI4-Lite: no exclusive accesses (", c, "LOCK must be 0)"});
    end
  endfunction

  // Kenh W
  function void monitor_w();
    if (w_waiting) begin
      w_wait_cnt++;
      if (w_wait_cnt == cfg.handshake_timeout) begin stalled = 1; check_rule("W_TIMEOUT", 1'b0, "WREADY timeout limit reached"); end
      check_rule("W_STABLE",      vif.monitor_cb.wvalid === 1'b1, "WVALID dropped before WREADY");
      if (vif.monitor_cb.wvalid === 1'b1) begin
        check_rule("W_STABLE_DATA", 1024'(vif.monitor_cb.wdata) === s_wdata, "WDATA changed while waiting for WREADY");
        check_rule("W_STABLE_STRB", 128'(vif.monitor_cb.wstrb) === s_wstrb, "WSTRB changed while waiting for WREADY");
        check_rule("W_STABLE_LAST", vif.monitor_cb.wlast === s_wlast, "WLAST changed while waiting for WREADY");
        check_rule("W_STABLE_USER", 8'(vif.monitor_cb.wuser) === s_wuser, "WUSER changed while waiting for WREADY");
      end else begin
        w_waiting = 0;   // VALID bi ha: bao mot lan, theo doi lai tu dau
      end
    end else if (vif.monitor_cb.wvalid === 1'b1 && vif.monitor_cb.wready !== 1'b1) begin
      w_waiting = 1; w_wait_cnt = 1;
      s_wdata = 1024'(vif.monitor_cb.wdata); s_wstrb = 128'(vif.monitor_cb.wstrb); s_wlast = vif.monitor_cb.wlast; s_wuser = 8'(vif.monitor_cb.wuser);
    end

    // A3.4.3: khi WVALID THAP thi strobe nen THAP hoac giu gia tri truoc
    if (vif.monitor_cb.wvalid !== 1'b1 && 128'(vif.monitor_cb.wstrb) !== prev_wstrb && vif.monitor_cb.wstrb !== '0)
      check_rec("WSTRB_IDLE", 1'b0, "WSTRB changed to a non-zero value while WVALID is LOW");
    prev_wstrb = 128'(vif.monitor_cb.wstrb);

    if (vif.monitor_cb.wvalid === 1'b1 && vif.monitor_cb.wready === 1'b1) begin
      w_waiting = 0;
      w_beats++;
      if (aw_w_q.size() == 0) w_pend_strb.push_back(128'(vif.monitor_cb.wstrb));
      if (aw_w_q.size() > 0) begin
        txn_t t = aw_w_q[0];
        bit [127:0] lanes = beat_lanes(t, w_beats - 1);
        bit [127:0] strb  = vif.monitor_cb.wstrb;
        if (!w_sync_lost)
        check_rule("WSTRB_ACTIVE_LANES", (strb & ~lanes) == 0,
                   $sformatf("WSTRB=0x%0h asserts bytes outside the active lanes 0x%0h of beat %0d (addr 0x%08h size %0d)",
                             vif.monitor_cb.wstrb, lanes, w_beats - 1, beat_addr(t, w_beats - 1), t.size));
        if (vif.monitor_cb.wlast === 1'b1) begin
          if (w_beats != t.len + 1) w_sync_lost = 1;   // cac beat sau khong con ghep duoc voi AW cua chung
          check_rule("WLAST_POSITION", w_beats == t.len + 1,
                     $sformatf("WLAST asserted at beat %0d, expected %0d beats (awlen=%0d)", w_beats, t.len + 1, t.len));
          w_done_sn[t.sn] = 1;
          void'(aw_w_q.pop_front());
          w_beats = 0;
          wlast_hs++;
        end else begin
          if (w_beats >= t.len + 1) w_sync_lost = 1;
          check_rule("WLAST_NOT_EARLY", w_beats < t.len + 1,
                     $sformatf("WLAST not asserted but %0d beats reached (awlen=%0d)", w_beats, t.len));
        end
      end else if (vif.monitor_cb.wlast === 1'b1) begin
        // burst W xong truoc handshake AW cua no
        w_early_q.push_back(w_beats - 1);
        w_early_strb.push_back(w_pend_strb);
        w_pend_strb.delete();
        w_beats = 0;
        wlast_hs++;
      end
    end
  endfunction

  // Kenh AR
  function void monitor_ar();
    if (ar_waiting) begin
      ar_wait_cnt++;
      if (ar_wait_cnt == cfg.handshake_timeout) begin stalled = 1; check_rule("AR_TIMEOUT", 1'b0, "ARREADY timeout limit reached"); end
      check_rule("AR_STABLE",        vif.monitor_cb.arvalid === 1'b1,      "ARVALID dropped before ARREADY");
      if (vif.monitor_cb.arvalid === 1'b1) begin
        check_rule("AR_STABLE_ADDR",   vif.monitor_cb.araddr === s_araddr,   "ARADDR changed while waiting for ARREADY");
        check_rule("AR_STABLE_LEN",    vif.monitor_cb.arlen === s_arlen,     "ARLEN changed while waiting for ARREADY");
        check_rule("AR_STABLE_SIZE",   vif.monitor_cb.arsize === s_arsize,   "ARSIZE changed while waiting for ARREADY");
        check_rule("AR_STABLE_BURST",  vif.monitor_cb.arburst === s_arburst, "ARBURST changed while waiting for ARREADY");
        check_rule("AR_STABLE_ID",     vif.monitor_cb.arid === s_arid,       "ARID changed while waiting for ARREADY");
        check_rule("AR_STABLE_LOCK",   vif.monitor_cb.arlock === s_arlock,   "ARLOCK changed while waiting for ARREADY");
        check_rule("AR_STABLE_CACHE",  vif.monitor_cb.arcache === s_arcache, "ARCACHE changed while waiting for ARREADY");
        check_rule("AR_STABLE_PROT",   vif.monitor_cb.arprot === s_arprot,   "ARPROT changed while waiting for ARREADY");
        check_rule("AR_STABLE_QOS",    vif.monitor_cb.arqos === s_arqos,     "ARQOS changed while waiting for ARREADY");
        check_rule("AR_STABLE_REGION", vif.monitor_cb.arregion === s_arregion, "ARREGION changed while waiting for ARREADY");
        check_rule("AR_STABLE_USER",   8'(vif.monitor_cb.aruser) === s_aruser, "ARUSER changed while waiting for ARREADY");
      end else begin
        ar_waiting = 0;   // VALID bi ha: bao mot lan, theo doi lai tu dau
      end
    end else if (vif.monitor_cb.arvalid === 1'b1) begin
      check_addr_channel(1'b0, vif.monitor_cb.araddr, vif.monitor_cb.arlen, vif.monitor_cb.arsize, vif.monitor_cb.arburst, vif.monitor_cb.arlock, vif.monitor_cb.arcache);
      if (vif.monitor_cb.arready !== 1'b1) begin
        ar_waiting = 1; ar_wait_cnt = 1;
        s_arid = vif.monitor_cb.arid; s_araddr = vif.monitor_cb.araddr; s_arlen = vif.monitor_cb.arlen; s_arsize = vif.monitor_cb.arsize;
        s_arburst = vif.monitor_cb.arburst; s_arlock = vif.monitor_cb.arlock; s_arcache = vif.monitor_cb.arcache; s_arprot = vif.monitor_cb.arprot;
        s_arqos = vif.monitor_cb.arqos; s_arregion = vif.monitor_cb.arregion; s_aruser = 8'(vif.monitor_cb.aruser);
      end
    end

    if (vif.monitor_cb.arvalid === 1'b1 && vif.monitor_cb.arready === 1'b1) begin
      txn_t t;
      ar_waiting = 0;
      ar_hs++;
      t.id = cfg.mask_id(vif.monitor_cb.arid); t.addr = vif.monitor_cb.araddr; t.len = vif.monitor_cb.arlen; t.size = vif.monitor_cb.arsize;
      t.burst = vif.monitor_cb.arburst; t.lock = vif.monitor_cb.arlock === 1'b1; t.beat = 0; t.excl_rd = 0;
      t.t0 = cyc; t.late = 0;
      t.cache = vif.monitor_cb.arcache; t.prot = vif.monitor_cb.arprot;
      check_region(vif.monitor_cb.araddr, vif.monitor_cb.arregion, "AR");
      ar_q[t.id].push_back(t);
      if (t.lock && !is_lite_mode) begin
        excl_rd[t.id] = t;
        excl_rd_done[t.id] = 0;
        excl_rd_okay[t.id] = 0;
        excl_broken[t.id] = 0;
      end
    end
  endfunction

  // Kenh B
  function void monitor_b();
    if (b_waiting) begin
      b_wait_cnt++;
      if (b_wait_cnt == cfg.handshake_timeout) begin stalled = 1; check_rule("B_TIMEOUT", 1'b0, "BREADY timeout limit reached"); end
      check_rule("B_STABLE",      vif.monitor_cb.bvalid === 1'b1, "BVALID dropped before BREADY");
      if (vif.monitor_cb.bvalid === 1'b1) begin
        check_rule("B_STABLE_RESP", vif.monitor_cb.bresp === s_bresp, "BRESP changed while waiting for BREADY");
        check_rule("B_STABLE_ID",   vif.monitor_cb.bid === s_bid, "BID changed while waiting for BREADY");
        check_rule("B_STABLE_USER", 8'(vif.monitor_cb.buser) === s_buser, "BUSER changed while waiting for BREADY");
      end else begin
        b_waiting = 0;   // VALID bi ha: bao mot lan, theo doi lai tu dau
      end
    end else if (vif.monitor_cb.bvalid === 1'b1 && vif.monitor_cb.bready !== 1'b1) begin
      b_waiting = 1; b_wait_cnt = 1;
      s_bresp = vif.monitor_cb.bresp; s_bid = vif.monitor_cb.bid; s_buser = 8'(vif.monitor_cb.buser);
    end

    if (vif.monitor_cb.bvalid === 1'b1 && vif.monitor_cb.bready === 1'b1) begin
      int id = cfg.mask_id(vif.monitor_cb.bid);
      b_waiting = 0;
      b_hs++;
      if (is_lite_mode)
        check_rule("LITE_BRESP_EXOKAY", vif.monitor_cb.bresp != 2'b01, "AXI4-Lite: BRESP must not be EXOKAY");
      if (aw_b_q.exists(id) && aw_b_q[id].size() > 0) begin
        txn_t t = aw_b_q[id].pop_front();
        w_done_sn.delete(t.sn);
        if (vif.monitor_cb.bresp == 2'b01) begin
          check_rule("BRESP_EXOKAY_MATCH", t.lock, "BRESP EXOKAY returned for a non-exclusive write");
          if (t.lock) begin
            check_rule("EXCL_WR_EXOKAY_NO_RD", t.excl_rd,
                       $sformatf("EXOKAY for exclusive write ID=%0d without a preceding exclusive read", id));
            // A7.2.3: lenh ghi exclusive fail (OKAY, bo nho khong cap nhat) khi o nho do
            // da bi master khac ghi sau lenh doc exclusive
            check_rule("EXCL_EXOKAY_AFTER_CONFLICT", !t.excl_conflict,
                       $sformatf("EXOKAY for exclusive write ID=%0d addr 0x%08h although another ID wrote the location after the exclusive read", id, t.addr));
            // A7.2.2, A7.2.5: slave da tra OKAY cho lenh doc exclusive la khong ho tro exclusive access
            check_rule("EXCL_WR_EXOKAY_RD_OKAY", !t.excl_rd_okay,
                       $sformatf("EXOKAY for exclusive write ID=%0d whose exclusive read was answered OKAY", id));
          end
        end
        // lenh ghi xong se pha cac reservation exclusive cua cac ID khac ma no chong vung
        if (vif.monitor_cb.bresp[1] == 1'b0) begin
          longint unsigned wlo, whi, rlo, rhi;
          txn_range(t, wlo, whi);
          foreach (excl_rd[rid])
            if (rid != id && excl_rd_done[rid] && t.t0 > excl_rd_done_cyc[rid]) begin
              txn_range(excl_rd[rid], rlo, rhi);
              if (wlo < rhi && rlo < whi) excl_broken[rid] = 1;
            end
        end
      end else if (aw_hs >= b_hs) begin
        // co lenh ghi outstanding nhung khong co cai nao mang ID nay
        check_rule("BID_MATCH", 1'b0, $sformatf("BID=%0d has no matching pending AWID", id));
      end
    end
  endfunction

  // Kenh R
  function void monitor_r();
    if (r_waiting) begin
      r_wait_cnt++;
      if (r_wait_cnt == cfg.handshake_timeout) begin stalled = 1; check_rule("R_TIMEOUT", 1'b0, "RREADY timeout limit reached"); end
      check_rule("R_STABLE",      vif.monitor_cb.rvalid === 1'b1, "RVALID dropped before RREADY");
      if (vif.monitor_cb.rvalid === 1'b1) begin
        check_rule("R_STABLE_DATA", 1024'(vif.monitor_cb.rdata) === s_rdata, "RDATA changed while waiting for RREADY");
        check_rule("R_STABLE_RESP", vif.monitor_cb.rresp === s_rresp, "RRESP changed while waiting for RREADY");
        check_rule("R_STABLE_LAST", vif.monitor_cb.rlast === s_rlast, "RLAST changed while waiting for RREADY");
        check_rule("R_STABLE_ID",   vif.monitor_cb.rid === s_rid, "RID changed while waiting for RREADY");
        check_rule("R_STABLE_USER", 8'(vif.monitor_cb.ruser) === s_ruser, "RUSER changed while waiting for RREADY");
      end else begin
        r_waiting = 0;   // VALID bi ha: bao mot lan, theo doi lai tu dau
      end
    end else if (vif.monitor_cb.rvalid === 1'b1 && vif.monitor_cb.rready !== 1'b1) begin
      r_waiting = 1; r_wait_cnt = 1;
      s_rdata = 1024'(vif.monitor_cb.rdata); s_rresp = vif.monitor_cb.rresp; s_rlast = vif.monitor_cb.rlast; s_rid = vif.monitor_cb.rid; s_ruser = 8'(vif.monitor_cb.ruser);
    end

    if (vif.monitor_cb.rvalid === 1'b1 && vif.monitor_cb.rready === 1'b1) begin
      int id = cfg.mask_id(vif.monitor_cb.rid);
      r_waiting = 0;
      if (is_lite_mode)
        check_rule("LITE_RRESP_EXOKAY", vif.monitor_cb.rresp != 2'b01, "AXI4-Lite: RRESP must not be EXOKAY");
      if (ar_q.exists(id) && ar_q[id].size() > 0) begin
        txn_t t = ar_q[id][0];
        if (vif.monitor_cb.rresp == 2'b01)
          check_rule("RRESP_EXOKAY_MATCH", t.lock, "RRESP EXOKAY returned for a non-exclusive read");
        if (t.lock && vif.monitor_cb.rresp == 2'b00 && excl_rd.exists(id) && excl_rd[id].addr == t.addr) excl_rd_okay[id] = 1;
        if (vif.monitor_cb.rresp[1] == 1'b0) begin
          logic [1023:0] rd = vif.monitor_cb.rdata;
          check_rule("NO_X_RDATA", !$isunknown(rd & lanes_to_bits(beat_lanes(t, t.beat))),
                     $sformatf("RDATA has X/Z on the active byte lanes of beat %0d (RID=%0d)", t.beat, id));
        end
        if (vif.monitor_cb.rlast === 1'b1) begin
          check_rule("RLAST_POSITION", t.beat == t.len,
                     $sformatf("RLAST asserted too early for RID=%0d, still %0d beats expected", id, t.len - t.beat));
          void'(ar_q[id].pop_front());
          rlast_hs++;
          if (t.lock && excl_rd.exists(id) && excl_rd[id].addr == t.addr) begin
            excl_rd_done[id] = 1;
            excl_rd_done_cyc[id] = cyc;
          end
        end else begin
          check_rule("RLAST_NOT_EARLY", t.beat < t.len,
                     $sformatf("RLAST not asserted on the last beat of RID=%0d (%0d beats)", id, t.len + 1));
          ar_q[id][0].beat++;
        end
      end else begin
        if (ar_hs > rlast_hs)
          check_rule("RID_MATCH", 1'b0, $sformatf("RID=%0d has no matching pending ARID", id));
        if (vif.monitor_cb.rlast === 1'b1) rlast_hs++;
      end
    end
  endfunction

  // Bao rule
  virtual function void check_no_x(string name, logic signal);
    check_rule({"NO_X_", name}, !$isunknown(signal), $sformatf("%s has unknown X/Z value", name));
  endfunction

  virtual function void check_rule(string rule_name, bit condition, string message);
    check_count++;
    if (!condition) begin
      error_count++;
      if (!rule_errors.exists(rule_name)) rule_errors[rule_name] = 0;
      rule_errors[rule_name]++;
      `uvm_error("AXI_PROTOCOL_CHECK", $sformatf("[%s] %s (error #%0d)", rule_name, message, rule_errors[rule_name]))
    end
  endfunction

  function bit strict_mode();
    bit s;
    if ($test$plusargs("VIP_STRICT")) return 1;
    if (uvm_config_db#(bit)::get(null, "*", "vip_strict", s)) return s;
    return cfg.strict_rec;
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
      `uvm_warning("AXI_PROTOCOL_CHECK", $sformatf("[%s] %s (recommendation; error with +VIP_STRICT)", rule_name, message))
  endfunction

  // So lan bao cua mot rule (ca loi va warning khuyen nghi)
  function int unsigned rule_count(string rule_name);
    return (rule_errors.exists(rule_name) ? rule_errors[rule_name] : 0) +
           (rule_warnings.exists(rule_name) ? rule_warnings[rule_name] : 0);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    foreach (rule_warnings[name])
      `uvm_info(get_type_name(), $sformatf("  Recommendation %-20s : %0d occurrences", name, rule_warnings[name]), UVM_NONE)
    if (error_count == 0)
      `uvm_info(get_type_name(), $sformatf("AXI Protocol Check PASSED: %0d rules checked, 0 violations", check_count), UVM_NONE)
    else begin
      `uvm_error(get_type_name(), $sformatf("AXI Protocol Check FAILED: %0d violations / %0d checks", error_count, check_count))
      foreach (rule_errors[name])
        `uvm_info(get_type_name(), $sformatf("  Rule %-20s : %0d violations", name, rule_errors[name]), UVM_NONE)
    end
  endfunction

endclass

`endif
