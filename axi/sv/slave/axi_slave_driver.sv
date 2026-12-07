`ifndef AXI_SLAVE_DRIVER_SV
`define AXI_SLAVE_DRIVER_SV

// Driver cho slave AXI active
//  - Mo hinh bo nho theo byte (do rong bus bat ky toi AXI_MAX_DATA_WIDTH)
//  - FIXED / INCR / WRAP, transfer narrow va khong can
//  - Exclusive access monitor (ngu nghia EXOKAY / OKAY)
//  - Do tre response (min/max_resp_delay) dem cho tung transaction tu handshake AR
//    (doc) hoac handshake W cuoi (ghi), SLVERR ngau nhien (err_inject_pct) va
//    tiem loi co chu dich (SLVERR / DECERR / du lieu sai, set_error())
//    lay tu cau hinh agent, hoac theo tung transaction tu sequence cua slave
//    (resp[0] / resp_delay), giong slave active cua APB va AHB
//  - Moi tin hieu deu lai va lay mau qua slave_cb
//  - Bo xu ly doc nhieu lenh outstanding:
//      * nhan AR doc lap voi R (toi da cfg.max_outstanding)
//      * cfg.enable_ooo_response   : response cua cac ID khac nhau xong
//                                    khong theo thu tu (cung ID thi giu thu tu)
//      * cfg.enable_read_interleave: xen ke beat cua cac ID khac nhau
//  - Bo xu ly ghi nhieu lenh outstanding:
//      * nhan AW doc lap voi W (du lieu W theo thu tu AW, AXI4),
//        toi da cfg.max_outstanding lenh ghi dang bay (dang cho dia chi hoac response)
//      * response B gui tu mot process rieng; khi bat cfg.enable_ooo_response
//        cac ID khac nhau duoc tra khong theo thu tu (cung ID thi giu thu tu)
class axi_slave_driver extends uvm_driver #(axi_seq_item);

  virtual axi_if vif;
  axi_agent_cfg cfg;

  // Mo hinh bo nho
  bit [7:0] mem[bit [AXI_MAX_ADDR_WIDTH-1:0]];

  // Exclusive access monitor
  typedef struct {
    bit [31:0] addr;
    int unsigned num_bytes;
    bit [AXI_MAX_ID_WIDTH-1:0] id;
    bit valid;
  } excl_entry_t;
  excl_entry_t excl_monitor[$]; // Cac reservation exclusive dang hieu luc

  // Trang thai tiem loi
  int unsigned wr_txn_count = 0;
  int unsigned rd_txn_count = 0;

  // Hang doi lenh doc outstanding (bo xu ly OOO)
  typedef struct {
    bit [AXI_MAX_ID_WIDTH-1:0]   id;
    bit [AXI_MAX_ADDR_WIDTH-1:0] start_addr;
    bit [AXI_MAX_ADDR_WIDTH-1:0] addr;      // dia chi cua beat tiep theo
    int        len;
    int        beat;                          // chi so beat tiep theo
    int        size;
    axi_burst_e burst;
    bit        is_exclusive;
    int        seq_no;                        // thu tu nhan
    bit        force_resp;                    // response chon luc nhan (err_inject_pct / sequence cua slave)
    axi_resp_e resp;
    int        first_delay;                   // so chu ky tu luc nhan AR toi beat dau tien
    int        wait_left;                     // so chu ky con phai doi truoc beat dau tien
    time       acc_time;                      // thoi diem handshake AR
    bit        fresh;                         // canh sau handshake chua duoc dem
    axi_inject_e inject;                      // vi pham phia slave do callback chon
  } pending_read_t;
  pending_read_t ooo_read_queue[$];
  int            rd_seq_no = 0;
  int unsigned   n_ooo_completions = 0;       // so lenh doc xong truoc mot lenh doc cu hon
  int unsigned   n_interleaved_beats = 0;

  // Response ghi outstanding
  typedef struct {
    bit [AXI_MAX_ID_WIDTH-1:0] id;
    axi_resp_e                 resp;
    int                        seq_no;        // thu tu nhan
    int                        delay;         // so chu ky con phai doi truoc response
    time                       acc_time;      // thoi diem handshake W cuoi
    bit                        fresh;         // canh sau handshake chua duoc dem
  } pending_b_t;
  pending_b_t    b_queue[$];
  typedef struct {
    bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
    bit [AXI_MAX_ID_WIDTH-1:0]   id;
    int                          len;
    int                          size;
    axi_burst_e                  burst;
    bit                          lock;
  } pending_aw_t;
  pending_aw_t   aw_queue[$];                  // dia chi ghi dang doi du lieu
  int            wr_seq_no = 0;
  int unsigned   n_ooo_b_completions = 0;     // so lenh ghi duoc tra truoc mot lenh ghi cu hon

  `uvm_component_utils(axi_slave_driver)
  `uvm_register_cb(axi_slave_driver, axi_slave_driver_cb)

  int unsigned n_injected = 0;   // vi pham phia slave do callback tiem vao

  function new(string name = "axi_slave_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "axi_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Response cua transaction tiep theo lay tu sequence cua slave, neu dang chay:
  // resp[0] va resp_delay de len cau hinh
  axi_seq_item cur_rsp;
  function bit seq_response(output axi_resp_e resp, output int delay);
    seq_item_port.try_next_item(cur_rsp);
    if (cur_rsp == null) return 0;
    resp  = (cur_rsp.resp.size() > 0) ? cur_rsp.resp[0] : AXI_RESP_OKAY;
    delay = cur_rsp.resp_delay;
    seq_item_port.item_done();
    cur_rsp = null;
    return 1;
  endfunction

  task run_phase(uvm_phase phase);
    // Xu ly reset: tao process, kill khi reset, roi chay lai.
    forever begin
      reset_signals();
      wait (vif.aresetn === 1'b1);
      `uvm_info("SLV_DRV", $sformatf("Reset released (OOO=%0d, interleave=%0d, max_outstanding=%0d)",
                cfg.enable_ooo_response, cfg.enable_read_interleave, cfg.max_outstanding), UVM_MEDIUM)

      // Fork co scope: disable fork chi kill cac process con trong begin/end nay
      fork begin
        fork
          accept_aw();
          accept_writes();
          respond_writes();
          accept_reads();
          respond_reads();
          @(negedge vif.aresetn);
        join_any
        disable fork;
      end join
      if (cur_rsp != null) begin
        seq_item_port.item_done();
        cur_rsp = null;
      end

      `uvm_info("SLV_DRV", "Reset detected - restarting slave driver processes", UVM_MEDIUM)
      ooo_read_queue.delete();
      b_queue.delete();
      aw_queue.delete();
      excl_monitor.delete();
      wr_txn_count = 0;
      rd_txn_count = 0;
    end
  endtask

  function void reset_signals();
    vif.slave_cb.awready <= 0;
    vif.slave_cb.wready  <= 0;
    vif.slave_cb.bvalid  <= 0;
    vif.slave_cb.bid     <= 0;
    vif.slave_cb.bresp   <= 0;
    vif.slave_cb.buser   <= 0;

    vif.slave_cb.arready <= 0;
    vif.slave_cb.rvalid  <= 0;
    vif.slave_cb.rid     <= 0;
    vif.slave_cb.rdata   <= 0;
    vif.slave_cb.rresp   <= 0;
    vif.slave_cb.rlast   <= 0;
    vif.slave_cb.ruser   <= 0;
  endfunction

  // Ham tinh dia chi
  function bit [AXI_MAX_ADDR_WIDTH-1:0] calc_next_addr(bit [AXI_MAX_ADDR_WIDTH-1:0] current_addr,
                                      bit [AXI_MAX_ADDR_WIDTH-1:0] start_addr,
                                      axi_burst_e burst, int size, int len);
    int unsigned num_bytes = (1 << size);
    int unsigned burst_len = len + 1;
    int unsigned wrap_boundary = num_bytes * burst_len;
    bit [AXI_MAX_ADDR_WIDTH-1:0] aligned_current = (current_addr / num_bytes) * num_bytes;

    case (burst)
      AXI_BURST_FIXED: return start_addr;
      AXI_BURST_INCR:  return aligned_current + num_bytes;
      AXI_BURST_WRAP: begin
        bit [AXI_MAX_ADDR_WIDTH-1:0] wrap_base = (start_addr / wrap_boundary) * wrap_boundary;
        // tinh theo offset: wrap_base + wrap_boundary bi tran khi block nam o dinh bo nho
        return wrap_base + ((aligned_current + num_bytes - wrap_base) % wrap_boundary);
      end
      default: return aligned_current + num_bytes;
    endcase
  endfunction

  // Nhan dia chi ghi (doc lap voi W)
  task accept_aw();
    forever begin
      pending_aw_t p;
      if (aw_queue.size() + b_queue.size() >= cfg.max_outstanding) begin
        vif.slave_cb.awready <= 0;
        @(vif.slave_cb iff (aw_queue.size() + b_queue.size() < cfg.max_outstanding));
      end
      vif.slave_cb.awready <= 1;
      @(vif.slave_cb iff (vif.slave_cb.awvalid && vif.aresetn));
      `uvm_info("SLV_DRV", $sformatf("AW accepted: AWADDR=0x%08h AWLEN=%0d AWID=%0d", vif.slave_cb.awaddr, vif.slave_cb.awlen, cfg.mask_id(vif.slave_cb.awid)), UVM_HIGH)
      p.addr  = vif.slave_cb.awaddr;
      p.id    = cfg.mask_id(vif.slave_cb.awid);
      p.len   = vif.slave_cb.awlen;
      p.size  = vif.slave_cb.awsize;
      p.burst = axi_burst_e'(vif.slave_cb.awburst);
      p.lock  = vif.slave_cb.awlock;
      vif.slave_cb.awready <= 0;
      aw_queue.push_back(p);
    end
  endtask

  // Nhan du lieu ghi: cac beat W cua AW dang cho cu nhat; response B
  // duoc dua vao hang doi (tiem loi va exclusive monitor quyet dinh response)
  task accept_writes();
    bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
    bit [AXI_MAX_ADDR_WIDTH-1:0] start_addr;
    bit [AXI_MAX_ID_WIDTH-1:0]   id;
    int          len;
    int          size_val;
    axi_burst_e  burst_val;
    bit          lock_val;
    bit          is_exclusive;
    bit          excl_pass;
    axi_resp_e   b_resp;
    bit [7:0]    wbytes[bit [AXI_MAX_ADDR_WIDTH-1:0]];
    pending_b_t  pb;

    forever begin
      pending_aw_t aw;
      vif.slave_cb.wready <= 0;
      if (aw_queue.size() == 0) @(vif.slave_cb iff (aw_queue.size() > 0));
      aw           = aw_queue.pop_front();
      addr         = aw.addr;
      start_addr   = aw.addr;
      id           = aw.id;
      len          = aw.len;
      size_val     = aw.size;
      burst_val    = aw.burst;
      lock_val     = aw.lock;
      is_exclusive = (lock_val == AXI_LOCK_EXCLUSIVE);
      wbytes.delete();

      // Nhan du lieu W (dem lai: lenh ghi exclusive fail thi khong duoc cap nhat bo nho)
      for (int i=0; i<=len; i++) begin
        int num_bytes = (cfg.data_width / 8);
        bit [AXI_MAX_ADDR_WIDTH-1:0] bus_base_addr;
        // WREADY duoc THAP khi WVALID dang cho (A3.2.1)
        if (cfg.wready_backpressure_pct > 0 && $urandom_range(0, 99) < cfg.wready_backpressure_pct) begin
          vif.slave_cb.wready <= 0;
          @(vif.slave_cb);
        end
        vif.slave_cb.wready <= 1;
        @(vif.slave_cb iff (vif.slave_cb.wvalid && vif.aresetn));
        bus_base_addr = (addr / num_bytes) * num_bytes;
        for (int j=0; j < num_bytes; j++)
          if (vif.slave_cb.wstrb[j]) wbytes[bus_base_addr + j] = vif.slave_cb.wdata[j*8 +: 8];
        vif.slave_cb.wready <= 0;
        if (i < len)
          addr = calc_next_addr(addr, start_addr, burst_val, size_val, len);
        if (i == len && !vif.slave_cb.wlast) `uvm_error("SLV", "WLAST missing on last write beat")
      end

      wr_txn_count++;

      // Xac dinh response B
      b_resp    = AXI_RESP_OKAY;
      excl_pass = 1;

      if (is_exclusive && cfg.enable_exclusive) begin
        excl_pass = check_exclusive_write(start_addr, id, (len+1) << size_val);
        b_resp    = excl_pass ? AXI_RESP_EXOKAY : AXI_RESP_OKAY; // exclusive fail = OKAY
      end

      // Ghi du lieu that theo thu tu nhan (lenh ghi thuong thi luon ghi, ghi exclusive chi khi thanh cong)
      if (excl_pass) begin
        foreach (wbytes[a]) mem[a] = wbytes[a];
        if (!is_exclusive) invalidate_exclusive(start_addr);
      end

      // Tiem loi (de len exclusive neu ca hai cung bat)
      if ($urandom_range(0, 99) < cfg.err_inject_pct) b_resp = AXI_RESP_SLVERR;
      if (should_inject_wr_error(start_addr)) begin
        if (cfg.err_inject_flags & AXI_ERR_BRESP_SLVERR)
          b_resp = AXI_RESP_SLVERR;
        else if (cfg.err_inject_flags & AXI_ERR_BRESP_DECERR)
          b_resp = AXI_RESP_DECERR;
      end

      pb.id     = id;
      pb.resp   = b_resp;
      pb.seq_no = wr_seq_no++;
      pb.delay  = (cfg.max_resp_delay > 0) ? (cfg.min_resp_delay + $urandom_range(0, cfg.max_resp_delay - cfg.min_resp_delay)) : 0;
      pb.acc_time = $time;
      pb.fresh    = 1;
      begin
        axi_resp_e r; int d;
        if (seq_response(r, d)) begin
          // OKAY tu sequence nghia la "khong loi": lenh ghi exclusive giu cau tra loi cua monitor
          if (r == AXI_RESP_OKAY && is_exclusive && cfg.enable_exclusive) r = excl_pass ? AXI_RESP_EXOKAY : AXI_RESP_OKAY;
          pb.resp = r; pb.delay = d;
        end
      end
      // callback: co the doi cau tra loi hoac chon mot vi pham phia slave
      begin
        axi_seq_item c = axi_seq_item::type_id::create("slv_rsp");
        c.direction = AXI_WRITE;  c.addr = start_addr;  c.id = id;  c.len = len;  c.size = size_val;
        c.burst = burst_val;  c.lock = axi_lock_e'(lock_val);
        c.resp.push_back(pb.resp);  c.resp_delay = pb.delay;
        `uvm_do_callbacks(axi_slave_driver, axi_slave_driver_cb, pre_respond(this, c))
        pb.resp  = (c.resp.size() > 0) ? c.resp[0] : pb.resp;
        pb.delay = c.resp_delay;
        if (c.inject == AXI_INJ_SLV_EXOKAY_NORMAL) begin pb.resp = AXI_RESP_EXOKAY; n_injected++; end
      end
      b_queue.push_back(pb);
    end
  endtask

  // Response ghi se gui tiep: lenh ghi cu nhat cua moi ID duoc xet khi het
  // do tre; o che do theo thu tu thi chi xet lenh ghi cu nhat. -1 = chua co cai nao san sang.
  function int pick_write();
    int cands[$];
    foreach (b_queue[i]) begin
      bit oldest_of_id = 1;
      for (int k = 0; k < i; k++)
        if (b_queue[k].id == b_queue[i].id) oldest_of_id = 0;
      if (!oldest_of_id || b_queue[i].delay > 0) continue;
      if (!cfg.enable_ooo_response) return (i == 0) ? 0 : -1;
      cands.push_back(i);
    end
    if (cands.size() == 0) return -1;
    return cands[$urandom_range(0, cands.size() - 1)];
  endfunction

  // Do tre cua response ghi dem tu canh dau tien sau handshake W cuoi
  // cua no, bat ke luc do kenh B co dang ban hay khong (giong lenh doc)
  function void b_count();
    foreach (b_queue[i]) begin
      if (b_queue[i].acc_time == $time) continue;
      if (b_queue[i].fresh)          b_queue[i].fresh = 0;
      else if (b_queue[i].delay > 0) b_queue[i].delay--;
    end
  endfunction

  task b_tick();
    @(vif.slave_cb);
    b_count();
  endtask

  // Kenh response ghi
  task respond_writes();
    forever begin
      int idx;
      if (b_queue.size() == 0) begin
        @(vif.slave_cb iff (b_queue.size() > 0));
        b_count();
      end
      idx = pick_write();
      if (idx < 0) begin                // chua lenh ghi nao toi thoi diem tra response
        vif.slave_cb.bvalid <= 0;
        b_tick();
        continue;
      end
      if (idx > 0) n_ooo_b_completions++;
      vif.slave_cb.bid    <= b_queue[idx].id;
      vif.slave_cb.bresp  <= b_queue[idx].resp;
      vif.slave_cb.buser  <= '0;
      vif.slave_cb.bvalid <= 1;
      do b_tick(); while (!(vif.slave_cb.bready && vif.aresetn));
      b_queue.delete(idx);
      if (b_queue.size() == 0) vif.slave_cb.bvalid <= 0;
    end
  endtask

  // Nhan dia chi doc (doc lap voi kenh R)
  task accept_reads();
    forever begin
      pending_read_t p;
      if (ooo_read_queue.size() >= cfg.max_outstanding) begin
        vif.slave_cb.arready <= 0;
        @(vif.slave_cb iff (ooo_read_queue.size() < cfg.max_outstanding));
      end
      vif.slave_cb.arready <= 1;
      @(vif.slave_cb iff (vif.slave_cb.arvalid && vif.aresetn));
      p.id           = cfg.mask_id(vif.slave_cb.arid);
      p.start_addr   = vif.slave_cb.araddr;
      p.addr         = vif.slave_cb.araddr;
      p.len          = vif.slave_cb.arlen;
      p.beat         = 0;
      p.size         = vif.slave_cb.arsize;
      p.burst        = axi_burst_e'(vif.slave_cb.arburst);
      p.is_exclusive = (vif.slave_cb.arlock == AXI_LOCK_EXCLUSIVE);
      p.seq_no       = rd_seq_no++;
      p.acc_time     = $time;
      p.fresh        = 1;
      p.force_resp   = ($urandom_range(0, 99) < cfg.err_inject_pct);
      p.resp         = AXI_RESP_SLVERR;
      p.first_delay  = (cfg.max_resp_delay > 0) ? (cfg.min_resp_delay + $urandom_range(0, cfg.max_resp_delay - cfg.min_resp_delay)) : 0;
      p.inject       = AXI_INJ_NONE;
      begin
        axi_resp_e r; int d;
        if (seq_response(r, d)) begin
          // OKAY tu sequence nghia la "khong loi": lenh doc exclusive duoc tra EXOKAY (A7.2)
          if (r == AXI_RESP_OKAY && p.is_exclusive && cfg.enable_exclusive) r = AXI_RESP_EXOKAY;
          p.force_resp = 1; p.resp = r; p.first_delay = d;
        end
      end
      // callback: co the doi cau tra loi hoac chon mot vi pham phia slave
      begin
        axi_seq_item c = axi_seq_item::type_id::create("slv_rsp");
        axi_resp_e   dflt = p.force_resp ? p.resp
                          : (p.is_exclusive && cfg.enable_exclusive) ? AXI_RESP_EXOKAY : AXI_RESP_OKAY;
        c.direction = AXI_READ;  c.addr = p.start_addr;  c.id = p.id;  c.len = p.len;  c.size = p.size;
        c.burst = p.burst;  c.lock = p.is_exclusive ? AXI_LOCK_EXCLUSIVE : AXI_LOCK_NORMAL;
        c.resp.push_back(dflt);  c.resp_delay = p.first_delay;
        `uvm_do_callbacks(axi_slave_driver, axi_slave_driver_cb, pre_respond(this, c))
        if (c.resp.size() > 0 && c.resp[0] != dflt) begin p.force_resp = 1; p.resp = c.resp[0]; end
        p.first_delay = c.resp_delay;
        p.wait_left   = c.resp_delay;
        p.inject      = c.inject;
        if (p.inject == AXI_INJ_SLV_EXOKAY_NORMAL) begin p.force_resp = 1; p.resp = AXI_RESP_EXOKAY; end
        if (p.inject inside {AXI_INJ_SLV_EXOKAY_NORMAL, AXI_INJ_SLV_RDATA_X}) n_injected++;
      end
      vif.slave_cb.arready <= 0;

      if (p.is_exclusive && cfg.enable_exclusive)
        register_exclusive(p.start_addr, p.id, (p.len+1) << p.size);

      rd_txn_count++;
      ooo_read_queue.push_back(p);
      `uvm_info("SLV_DRV", $sformatf("AR accepted: ARADDR=0x%08h ARLEN=%0d ARID=%0d (outstanding=%0d)",
                p.start_addr, p.len, p.id, ooo_read_queue.size()), UVM_HIGH)
    end
  endtask

  // Chon lenh doc outstanding nao gui beat tiep theo; -1 neu chua co cai nao san sang.
  // Transaction cung ID luon xong theo thu tu nhan, va lenh doc chi
  // bat dau khi da het do tre response cua no.
  function int pick_read(int current);
    int cands[$];
    if (current >= 0 && !cfg.enable_read_interleave) return current; // xong burst hien tai truoc
    if (!cfg.enable_ooo_response)                                    // chat che theo thu tu
      return (ooo_read_queue[0].wait_left == 0) ? 0 : -1;
    foreach (ooo_read_queue[i]) begin
      bit oldest_of_id = 1;
      for (int k = 0; k < i; k++)
        if (ooo_read_queue[k].id == ooo_read_queue[i].id) oldest_of_id = 0;
      if (oldest_of_id && ooo_read_queue[i].wait_left == 0) cands.push_back(i);
    end
    if (cands.size() == 0) return -1;
    return cands[$urandom_range(0, cands.size()-1)];
  endfunction

  // Do tre cua lenh doc dem tu canh dau tien sau handshake AR,
  // bat ke luc do kenh R co dang ban hay khong.
  function void r_count();
    foreach (ooo_read_queue[i]) begin
      if (ooo_read_queue[i].acc_time == $time) continue;
      if (ooo_read_queue[i].fresh)               ooo_read_queue[i].fresh = 0;
      else if (ooo_read_queue[i].wait_left > 0)  ooo_read_queue[i].wait_left--;
    end
  endfunction

  task r_tick();
    @(vif.slave_cb);
    r_count();
  endtask

  // Bo tra du lieu doc
  task respond_reads();
    int cur = -1;     // chi so burst dang gui (khong xen ke)
    int last_id = -1;
    forever begin
      int idx;
      logic [AXI_MAX_DATA_WIDTH-1:0] rdata;
      axi_resp_e r_resp;
      int num_bytes = (cfg.data_width / 8);
      bit [AXI_MAX_ADDR_WIDTH-1:0] bus_base_addr;
      bit done;

      if (ooo_read_queue.size() == 0) begin
        cur = -1;
        @(vif.slave_cb iff (ooo_read_queue.size() > 0));
        r_count();
      end

      idx = pick_read(cur);
      if (idx < 0) begin                // chua lenh doc nao toi thoi diem tra response
        vif.slave_cb.rvalid <= 0;
        vif.slave_cb.rlast  <= 0;
        r_tick();
        continue;
      end
      if (ooo_read_queue[idx].beat == 0 && ooo_read_queue[idx].seq_no != ooo_read_queue[0].seq_no)
        n_ooo_completions++;
      if (last_id >= 0 && last_id != ooo_read_queue[idx].id && cur >= 0)
        n_interleaved_beats++;

      bus_base_addr = (ooo_read_queue[idx].addr / num_bytes) * num_bytes;
      rdata = '0;
      for (int j = 0; j < num_bytes; j++)
        if (mem.exists(bus_base_addr + j)) rdata[j*8 +: 8] = mem[bus_base_addr + j];

      r_resp = (ooo_read_queue[idx].is_exclusive && cfg.enable_exclusive) ? AXI_RESP_EXOKAY : AXI_RESP_OKAY;

      if (ooo_read_queue[idx].force_resp) r_resp = ooo_read_queue[idx].resp;
      if (should_inject_rd_error(ooo_read_queue[idx].start_addr)) begin
        if (cfg.err_inject_flags & AXI_ERR_RRESP_SLVERR)      r_resp = AXI_RESP_SLVERR;
        else if (cfg.err_inject_flags & AXI_ERR_RRESP_DECERR) r_resp = AXI_RESP_DECERR;
        if (cfg.err_inject_flags & AXI_ERR_RDATA_CORRUPT)     rdata  = rdata ^ {(AXI_MAX_DATA_WIDTH/32){32'hDEAD_BEEF}};
      end

      if (ooo_read_queue[idx].inject == AXI_INJ_SLV_RDATA_X) rdata = 'x;   // vi pham: X tren RDATA
      done = (ooo_read_queue[idx].beat == ooo_read_queue[idx].len);
      vif.slave_cb.rdata  <= rdata;
      vif.slave_cb.rid    <= ooo_read_queue[idx].id;
      vif.slave_cb.rresp  <= r_resp;
      vif.slave_cb.ruser  <= '0;
      vif.slave_cb.rlast  <= done;
      vif.slave_cb.rvalid <= 1;
      do r_tick(); while (!(vif.slave_cb.rready && vif.aresetn));
      last_id = ooo_read_queue[idx].id;

      if (done) begin
        ooo_read_queue.delete(idx);
        cur = -1;
      end else begin
        ooo_read_queue[idx].addr = calc_next_addr(ooo_read_queue[idx].addr, ooo_read_queue[idx].start_addr,
                                                  ooo_read_queue[idx].burst, ooo_read_queue[idx].size,
                                                  ooo_read_queue[idx].len);
        ooo_read_queue[idx].beat++;
        cur = idx;
      end
      if (ooo_read_queue.size() == 0) begin
        vif.slave_cb.rvalid <= 0;
        vif.slave_cb.rlast  <= 0;
      end
    end
  endtask

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (rd_txn_count > 0 || wr_txn_count > 0)
      `uvm_info("SLV_DRV", $sformatf("Active slave: writes=%0d reads=%0d out-of-order completions=%0d (B: %0d) interleaved beats=%0d",
                wr_txn_count, rd_txn_count, n_ooo_completions, n_ooo_b_completions, n_interleaved_beats), UVM_NONE)
  endfunction

  // Ham tien ich cho bo nho
  function bit [AXI_MAX_DATA_WIDTH-1:0] read_mem(bit [AXI_MAX_ADDR_WIDTH-1:0] addr);
    bit [AXI_MAX_DATA_WIDTH-1:0] rdata = '0;
    int num_bytes = (cfg.data_width / 8);
    bit [AXI_MAX_ADDR_WIDTH-1:0] bus_base_addr = (addr / num_bytes) * num_bytes;
    for (int j = 0; j < num_bytes; j++)
      if (mem.exists(bus_base_addr + j)) rdata[j*8 +: 8] = mem[bus_base_addr + j];
    return rdata;
  endfunction

  // Exclusive access monitor
  function void register_exclusive(bit [31:0] addr, bit [AXI_MAX_ID_WIDTH-1:0] id, int num_bytes);
    excl_entry_t entry;
    foreach (excl_monitor[i]) begin
      if (excl_monitor[i].id == id) begin
        excl_monitor.delete(i);
        break;
      end
    end
    entry.addr      = addr;
    entry.num_bytes = num_bytes;
    entry.id        = id;
    entry.valid     = 1;
    excl_monitor.push_back(entry);
    `uvm_info("SLV_EXCL", $sformatf("Registered exclusive: ID=%0d addr=0x%08h size=%0d", id, addr, num_bytes), UVM_MEDIUM)
  endfunction

  function bit check_exclusive_write(bit [31:0] addr, bit [AXI_MAX_ID_WIDTH-1:0] id, int num_bytes);
    foreach (excl_monitor[i]) begin
      if (excl_monitor[i].valid &&
          excl_monitor[i].id == id &&
          excl_monitor[i].addr == addr &&
          excl_monitor[i].num_bytes == num_bytes) begin
        excl_monitor[i].valid = 0;
        `uvm_info("SLV_EXCL", $sformatf("Exclusive PASS: ID=%0d addr=0x%08h", id, addr), UVM_MEDIUM)
        foreach (excl_monitor[j]) begin
          if (j != i && excl_monitor[j].valid && excl_monitor[j].addr == addr)
            excl_monitor[j].valid = 0;
        end
        return 1;
      end
    end
    `uvm_info("SLV_EXCL", $sformatf("Exclusive FAIL: ID=%0d addr=0x%08h (no matching reservation)", id, addr), UVM_MEDIUM)
    return 0;
  endfunction

  // Lenh ghi thuong vao dia chi da reservation se xoa reservation do
  function void invalidate_exclusive(bit [31:0] addr);
    foreach (excl_monitor[i])
      if (excl_monitor[i].valid && excl_monitor[i].addr == addr) excl_monitor[i].valid = 0;
  endfunction

  // Ham tien ich cho tiem loi
  function bit should_inject_wr_error(bit [31:0] addr);
    if (cfg.err_inject_flags == AXI_ERR_NONE) return 0;
    if (!(cfg.err_inject_flags & (AXI_ERR_BRESP_SLVERR | AXI_ERR_BRESP_DECERR))) return 0;
    if (cfg.err_inject_after_n > 0 && wr_txn_count <= cfg.err_inject_after_n) return 0;
    if (cfg.err_inject_addr >= 0 && addr != cfg.err_inject_addr) return 0;
    return 1;
  endfunction

  function bit should_inject_rd_error(bit [31:0] addr);
    if (cfg.err_inject_flags == AXI_ERR_NONE) return 0;
    if (!(cfg.err_inject_flags & (AXI_ERR_RRESP_SLVERR | AXI_ERR_RRESP_DECERR | AXI_ERR_RDATA_CORRUPT))) return 0;
    if (cfg.err_inject_after_n > 0 && rd_txn_count <= cfg.err_inject_after_n) return 0;
    if (cfg.err_inject_addr >= 0 && addr != cfg.err_inject_addr) return 0;
    return 1;
  endfunction

endclass : axi_slave_driver

`endif
