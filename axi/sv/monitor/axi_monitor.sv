// Monitor AXI4 / AXI4-Lite, dung cho ca agent master va agent slave.

`ifndef AXI_MONITOR_SV
`define AXI_MONITOR_SV

class axi_monitor extends uvm_monitor;
  `uvm_component_utils(axi_monitor)

  axi_agent_cfg  cfg;
  virtual axi_if vif;

  uvm_analysis_port #(axi_seq_item) ap;

  // Cac beat du lieu ghi duoc dem lai toi WLAST
  typedef struct {
    logic [AXI_MAX_DATA_WIDTH-1:0] data[$];
    bit [AXI_MAX_STRB_WIDTH-1:0] strb[$];
    longint unsigned             last_cyc;   // chu ky cua handshake WLAST
  } w_burst_t;

  // Duong ghi
  axi_seq_item aw_pending[$];       // cac item AW dang doi du lieu W
  w_burst_t    w_burst_q[$];        // cac burst W da xong dang doi AW
  w_burst_t    current_w_burst;     // cac beat cua burst dang chay
  axi_seq_item w_complete[$];       // AW + toan bo du lieu W, dang doi B
  longint unsigned w_last_cyc[axi_seq_item];

  // Duong doc
  axi_seq_item ar_pending[int][$];  // key = ARID (moi ID mot FIFO)
  int          ar_id_order[$];      // thu tu AR, dung khi phai ghep du phong
  longint unsigned ar_cyc[axi_seq_item];

  longint unsigned cyc;             // so chu ky clock tu luc nha reset
  int unsigned     aw_idle, ar_idle; // so chu ky khong co AWVALID / ARVALID tu handshake gan nhat

  function new(string name = "axi_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "axi_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Trang thai cua tung kenh duoc xoa moi lan nha reset
  virtual task run_phase(uvm_phase phase);
    forever begin
      wait (vif.aresetn === 1'b1);
      clear_state();
      fork begin
        fork
          count_cycles();
          collect_aw();
          collect_w();
          collect_b();
          collect_ar();
          collect_r();
          @(negedge vif.aresetn);
        join_any
        disable fork;
      end join
      publish_aborted_writes();
      `uvm_info(get_type_name(), "Bus reset: transactions in progress dropped", UVM_MEDIUM)
    end
  endtask

  // Lenh ghi da duoc nhan dia chi nhung response B chua xong truoc khi
  // reset: slave co the da ghi hoac chua ghi du lieu, nen chung duoc
  // gui ra voi aborted = 1 (scoreboard danh dau cac byte do la khong xac dinh).
  // Lenh doc dang bay khong anh huong bo nho nen chi can bo di.
  virtual function void publish_aborted_writes();
    foreach (w_complete[i]) begin w_complete[i].aborted = 1; ap.write(w_complete[i]); end
    foreach (aw_pending[i]) begin aw_pending[i].aborted = 1; ap.write(aw_pending[i]); end
  endfunction

  virtual function void clear_state();
    aw_pending.delete(); w_burst_q.delete(); w_complete.delete();
    current_w_burst.data.delete(); current_w_burst.strb.delete();
    ar_pending.delete(); ar_id_order.delete();
    w_last_cyc.delete(); ar_cyc.delete();
    cyc = 0;  aw_idle = 0;  ar_idle = 0;
  endfunction

  // dong thoi dem so chu ky khong co AWVALID / ARVALID tu handshake dia chi
  // gan nhat (khoang idle bao trong item.delay)
  virtual task count_cycles();
    forever begin
      @(vif.monitor_cb);
      cyc++;
      if (vif.monitor_cb.awvalid !== 1'b1) aw_idle++;
      if (vif.monitor_cb.arvalid !== 1'b1) ar_idle++;
    end
  endtask

  // Ghep cac burst AW va W dang co, bat ke thu tu toi
  function void try_match_aw_w();
    while (aw_pending.size() > 0 && w_burst_q.size() > 0) begin
      axi_seq_item item = aw_pending.pop_front();
      w_burst_t wburst  = w_burst_q.pop_front();
      item.data = wburst.data;
      item.strb = wburst.strb;
      w_last_cyc[item] = wburst.last_cyc;
      w_complete.push_back(item);
    end
  endfunction

  virtual task collect_aw();
    forever begin
      axi_seq_item item;
      @(vif.monitor_cb iff (vif.monitor_cb.awvalid === 1'b1 && vif.monitor_cb.awready === 1'b1));
      item = axi_seq_item::type_id::create("aw_item");
      item.direction  = AXI_WRITE;
      item.addr       = vif.monitor_cb.awaddr;
      item.id         = cfg.mask_id(vif.monitor_cb.awid);
      item.len        = vif.monitor_cb.awlen;
      item.size       = vif.monitor_cb.awsize;
      item.burst      = axi_burst_e'(vif.monitor_cb.awburst);
      item.lock       = axi_lock_e'(vif.monitor_cb.awlock);
      item.cache      = vif.monitor_cb.awcache;
      item.prot       = vif.monitor_cb.awprot;
      item.qos        = vif.monitor_cb.awqos;
      item.region     = vif.monitor_cb.awregion;
      item.user       = vif.monitor_cb.awuser;
      item.delay      = aw_idle;  aw_idle = 0;
      item.data_width = cfg.data_width;
      item.protocol   = cfg.protocol;
      aw_pending.push_back(item);
      try_match_aw_w();
    end
  endtask

  // W co the toi truoc, cung luc hoac sau AW cua no
  virtual task collect_w();
    forever begin
      @(vif.monitor_cb iff (vif.monitor_cb.wvalid === 1'b1 && vif.monitor_cb.wready === 1'b1));
      current_w_burst.data.push_back(vif.monitor_cb.wdata);
      current_w_burst.strb.push_back(vif.monitor_cb.wstrb);
      if (vif.monitor_cb.wlast) begin
        current_w_burst.last_cyc = cyc;
        w_burst_q.push_back(current_w_burst);
        current_w_burst.data.delete();
        current_w_burst.strb.delete();
        try_match_aw_w();
      end
    end
  endtask

  // B ghep theo BID; lay lenh ghi xong cu nhat khi ID khong duoc tra lai
  // (bridge, AXI4-Lite)
  virtual task collect_b();
    forever begin
      int found = -1;
      @(vif.monitor_cb iff (vif.monitor_cb.bvalid === 1'b1 && vif.monitor_cb.bready === 1'b1));
      #0;  // de cac collector AW/W cua cung chu ky ghep xong
      // ID duoc so tren cfg.id_width bit (mask_id doc X/Z thanh 0)
      foreach (w_complete[i])
        if (w_complete[i].id == cfg.mask_id(vif.monitor_cb.bid)) begin found = i; break; end
      if (found < 0 && w_complete.size() > 0) found = 0;
      if (found >= 0) begin
        axi_seq_item item = w_complete[found];
        w_complete.delete(found);
        item.resp.push_back(axi_resp_e'(vif.monitor_cb.bresp));
        item.resp_delay = cyc - w_last_cyc[item];
        w_last_cyc.delete(item);
        `uvm_info("MON_WR", $sformatf("Observed WRITE addr=0x%08h data[0]=0x%08h resp=%s (ID=%0d)",
                  item.addr, item.data[0], item.resp[0].name(), item.id), UVM_HIGH)
        ap.write(item);
      end else
        `uvm_warning("MON", $sformatf("BID=%0h received but no matching completed write found", cfg.mask_id(vif.monitor_cb.bid)))
    end
  endtask

  virtual task collect_ar();
    forever begin
      axi_seq_item item;
      int id;
      @(vif.monitor_cb iff (vif.monitor_cb.arvalid === 1'b1 && vif.monitor_cb.arready === 1'b1));
      item = axi_seq_item::type_id::create("ar_item");
      item.direction  = AXI_READ;
      item.addr       = vif.monitor_cb.araddr;
      item.id         = cfg.mask_id(vif.monitor_cb.arid);
      item.len        = vif.monitor_cb.arlen;
      item.size       = vif.monitor_cb.arsize;
      item.burst      = axi_burst_e'(vif.monitor_cb.arburst);
      item.lock       = axi_lock_e'(vif.monitor_cb.arlock);
      item.cache      = vif.monitor_cb.arcache;
      item.prot       = vif.monitor_cb.arprot;
      item.qos        = vif.monitor_cb.arqos;
      item.region     = vif.monitor_cb.arregion;
      item.user       = vif.monitor_cb.aruser;
      item.delay      = ar_idle;  ar_idle = 0;
      item.data_width = cfg.data_width;
      item.protocol   = cfg.protocol;
      ar_cyc[item]    = cyc;
      id = item.id;
      if (!ar_pending.exists(id)) ar_pending[id] = {};
      ar_pending[id].push_back(item);
      ar_id_order.push_back(id);
    end
  endtask

  // R ghep theo RID; lay lenh doc dang cho cu nhat khi ID khong duoc tra lai
  virtual task collect_r();
    forever begin
      int rid_val, active_id = -1;
      @(vif.monitor_cb iff (vif.monitor_cb.rvalid === 1'b1 && vif.monitor_cb.rready === 1'b1));
      #0;  // de collector AR cua cung chu ky dua item vao hang doi
      rid_val = cfg.mask_id(vif.monitor_cb.rid);
      if (ar_pending.exists(rid_val) && ar_pending[rid_val].size() > 0)
        active_id = rid_val;
      else
        while (ar_id_order.size() > 0) begin
          int cand_id = ar_id_order[0];
          if (ar_pending.exists(cand_id) && ar_pending[cand_id].size() > 0) begin active_id = cand_id; break; end
          void'(ar_id_order.pop_front());
        end

      if (active_id >= 0 && ar_pending[active_id].size() > 0) begin
        axi_seq_item cur = ar_pending[active_id][0];
        if (cur.data.size() == 0) begin
          cur.resp_delay = cyc - ar_cyc[cur];
          ar_cyc.delete(cur);
        end
        cur.data.push_back(vif.monitor_cb.rdata);
        cur.resp.push_back(axi_resp_e'(vif.monitor_cb.rresp));
        if (vif.monitor_cb.rlast) begin
          void'(ar_pending[active_id].pop_front());
          if (ar_pending[active_id].size() == 0) ar_pending.delete(active_id);
          foreach (ar_id_order[idx])
            if (ar_id_order[idx] == active_id) begin ar_id_order.delete(idx); break; end
          `uvm_info("MON_RD", $sformatf("Observed READ addr=0x%08h data[0]=0x%08h (ID=%0d, %0d beats)",
                    cur.addr, cur.data[0], cur.id, cur.data.size()), UVM_HIGH)
          ap.write(cur);
        end
      end else
        `uvm_warning("MON", $sformatf("RID=%0h received but no matching pending read found", rid_val))
    end
  endtask

endclass : axi_monitor

`endif // AXI_MONITOR_SV
