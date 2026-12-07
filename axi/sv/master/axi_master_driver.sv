`ifndef AXI_MASTER_DRIVER_SV
`define AXI_MASTER_DRIVER_SV

// Driver master AXI4
//   Mot process lay item tu sequencer, nam process lai nam kenh;
//   co nhieu transaction outstanding (gioi han max_outstanding_wr
//   / max_outstanding_rd), B va R ghep theo ID, nen chap nhan response
//   khong theo thu tu va xen ke. Response tra ve bang put_response.
//   Moi tin hieu deu lai va lay mau qua master_cb.
class axi_master_driver extends uvm_driver #(axi_seq_item);
  `uvm_component_utils(axi_master_driver)
  `uvm_register_cb(axi_master_driver, axi_master_driver_cb)

  axi_agent_cfg  cfg;
  virtual axi_if vif;

  mailbox #(axi_seq_item) aw_mbx, w_mbx, b_mbx, ar_mbx, r_mbx;

  // Slot cho transaction outstanding (cfg.max_outstanding_wr/rd, 0 = khong gioi han):
  // lay truoc khi phat transaction, tra lai khi co B / RLAST
  semaphore wr_slots, rd_slots;

  // Cac transaction dang doi response, va item da lay tu sequencer
  // nhung chua vao hang doi (reset se ket thuc tat ca, aborted = 1)
  axi_seq_item wr_outstanding[$], rd_outstanding[$];
  axi_seq_item cur_req;

  // Gia tri READY da lai (khong doc lai duoc clockvar output)
  bit bready_q, rready_q;
  int unsigned b_stall, r_stall;   // so chu ky con lai cua mot lan BREADY / RREADY thap
  int unsigned aw_issued, w_started;   // cac burst ghi da lai AWVALID / beat W dau tien

  int unsigned n_injected = 0;
  int unsigned n_aborted  = 0;

  function new(string name = "axi_master_driver", uvm_component parent = null);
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

  // Mailbox cua cac kenh va slot outstanding duoc tao lai sau moi lan reset;
  // item bi ARESETn cat ngang thi ket thuc voi aborted = 1
  virtual task run_phase(uvm_phase phase);
    forever begin
      reset_signals();
      aw_mbx = new(); w_mbx = new(); b_mbx = new(); ar_mbx = new(); r_mbx = new();
      wr_slots = new((cfg.max_outstanding_wr > 0) ? cfg.max_outstanding_wr : 32'h7FFF_FFFF);
      rd_slots = new((cfg.max_outstanding_rd > 0) ? cfg.max_outstanding_rd : 32'h7FFF_FFFF);
      aw_issued = 0; w_started = 0;
      wait (vif.aresetn === 1'b1);
      @(vif.master_cb);
      fork begin
        fork
          get_items();
          aw_thread();
          w_thread();
          b_thread();
          ar_thread();
          r_thread();
          @(negedge vif.aresetn);
        join_any
        disable fork;
      end join
      abort_pending();
    end
  endtask

  virtual function void reset_signals();
    vif.master_cb.awvalid  <= 0;  vif.master_cb.awid     <= 0;  vif.master_cb.awaddr <= 0;
    vif.master_cb.awlen    <= 0;  vif.master_cb.awsize   <= 0;  vif.master_cb.awburst <= 0;
    vif.master_cb.awlock   <= 0;  vif.master_cb.awcache  <= 0;  vif.master_cb.awprot <= 0;
    vif.master_cb.awqos    <= 0;  vif.master_cb.awregion <= 0;  vif.master_cb.awuser <= 0;
    vif.master_cb.wvalid   <= 0;  vif.master_cb.wdata    <= 0;  vif.master_cb.wstrb  <= 0;
    vif.master_cb.wlast    <= 0;  vif.master_cb.wuser    <= 0;
    vif.master_cb.bready   <= 0;  bready_q = 0;
    vif.master_cb.arvalid  <= 0;  vif.master_cb.arid     <= 0;  vif.master_cb.araddr <= 0;
    vif.master_cb.arlen    <= 0;  vif.master_cb.arsize   <= 0;  vif.master_cb.arburst <= 0;
    vif.master_cb.arlock   <= 0;  vif.master_cb.arcache  <= 0;  vif.master_cb.arprot <= 0;
    vif.master_cb.arqos    <= 0;  vif.master_cb.arregion <= 0;  vif.master_cb.aruser <= 0;
    vif.master_cb.rready   <= 0;  rready_q = 0;
  endfunction

  // AxREGION phai giu nguyen trong moi vung dia chi 4KB (IHI 0022E A8.2.1): transaction
  // dau tien toi mot trang quyet dinh region cua trang do, cac item sau toi trang do dung lai
  // region nay du chung xin region nao. Bang nay dung chung cho moi driver master (cac master
  // toi cung slave thi thong nhat voi nhau) va giu nguyen qua reset.
  static bit [3:0] page_region[int];
  function void fix_region(axi_seq_item item);
    int page = item.addr[31:12];
    if (page_region.exists(page)) item.region = page_region[page];
    else                          page_region[page] = item.region;
  endfunction

  // Reset cat ngang cac transaction dang bay: tra lai tung cai
  virtual function void abort_pending();
    axi_seq_item it;
    while (b_mbx.try_get(it)) wr_outstanding.push_back(it);
    while (r_mbx.try_get(it)) rd_outstanding.push_back(it);
    if (cur_req != null) begin
      seq_item_port.item_done();
      if (cur_req.direction == AXI_WRITE) wr_outstanding.push_back(cur_req);
      else                                rd_outstanding.push_back(cur_req);
      cur_req = null;
    end
    foreach (wr_outstanding[i]) begin wr_outstanding[i].aborted = 1; n_aborted++; send_response(wr_outstanding[i]); end
    foreach (rd_outstanding[i]) begin rd_outstanding[i].aborted = 1; n_aborted++; send_response(rd_outstanding[i]); end
    wr_outstanding.delete();
    rd_outstanding.delete();
    if (n_aborted > 0) `uvm_info(get_type_name(), "Bus reset: transactions in flight aborted", UVM_MEDIUM)
  endfunction

  // Item duoc lay bang try_next_item theo tung buoc clocking event, giong
  // master APB va AHB: moi lenh lai cua cac process kenh deu phat ngay
  // sau mot canh (nen co tren bus o canh tiep theo), va reset khong bao gio
  // cat ngang mot get_next_item dang cho
  virtual task get_items();
    forever begin
      seq_item_port.try_next_item(cur_req);
      if (cur_req == null) begin
        @(vif.master_cb);
        continue;
      end
      // Callback (bo tiem loi co the sua item o day)
      `uvm_do_callbacks(axi_master_driver, axi_master_driver_cb, pre_send(this, cur_req))
      if (cur_req.inject != AXI_INJ_NONE) n_injected++;
      // Giu ID cua item khop voi do rong ID vat ly de viec ghep
      // BID/RID dung voi response khong theo thu tu
      cur_req.id = cfg.mask_id(cur_req.id);
      // Chan (tuc la ham sequence lai) khi da cham gioi han outstanding
      if (cur_req.direction == AXI_WRITE) wr_slots.get(1);
      else                                rd_slots.get(1);
      if (cur_req.direction == AXI_WRITE) begin
        aw_mbx.put(cur_req); w_mbx.put(cur_req); b_mbx.put(cur_req);
      end else begin
        ar_mbx.put(cur_req); r_mbx.put(cur_req);
      end
      // Nha sequence ngay: cho phep nhieu transaction outstanding
      seq_item_port.item_done();
      cur_req = null;
    end
  endtask

  virtual task aw_thread();
    axi_seq_item item;
    forever begin
      aw_mbx.get(item);
      repeat (item.delay) @(vif.master_cb);
      fix_region(item);
      vif.master_cb.awaddr   <= item.addr;
      vif.master_cb.awid     <= item.id;
      vif.master_cb.awlen    <= item.len;
      vif.master_cb.awsize   <= item.size;
      vif.master_cb.awburst  <= item.burst;
      vif.master_cb.awlock   <= item.lock;
      vif.master_cb.awcache  <= item.cache;
      vif.master_cb.awprot   <= item.prot;
      vif.master_cb.awqos    <= item.qos;
      vif.master_cb.awregion <= item.region;
      vif.master_cb.awuser   <= item.user;
      vif.master_cb.awvalid  <= 1;
      aw_issued++;
      @(vif.master_cb iff vif.master_cb.awready === 1'b1);
      vif.master_cb.awvalid  <= 0;
    end
  endtask

  virtual task w_thread();
    axi_seq_item item;
    forever begin
      w_mbx.get(item);
      // du lieu ghi cung co the di sau dia chi (A3.3.1): WVALID 1-2 chu ky sau AWVALID cua
      // burst nay, khong bao gio doi AWREADY
      if (cfg.w_after_aw_pct > 0 && $urandom_range(99) < cfg.w_after_aw_pct) begin
        while (aw_issued <= w_started) @(vif.master_cb);
        repeat ($urandom_range(2, 1)) @(vif.master_cb);
      end
      w_started++;
      `uvm_info("DRV_W", $sformatf("W burst start: %0d beats", item.data.size()), UVM_HIGH)
      foreach (item.data[i]) begin
        // master duoc de WVALID thap giua cac beat cua burst (A3.2.1)
        if (cfg.wvalid_gap_pct > 0 && $urandom_range(99) < cfg.wvalid_gap_pct) begin
          vif.master_cb.wvalid <= 0;
          repeat ($urandom_range(2, 1)) @(vif.master_cb);
        end
        vif.master_cb.wdata <= item.data[i];
        vif.master_cb.wstrb <= item.strb[i];
        vif.master_cb.wuser <= item.user;
        case (item.inject)
          AXI_INJ_WLAST_DROP:  vif.master_cb.wlast <= 0;                                  // vi pham: khong co WLAST
          AXI_INJ_WLAST_EARLY: vif.master_cb.wlast <= (i == item.len) || (i == item.len/2); // vi pham: WLAST som
          default:             vif.master_cb.wlast <= (i == item.len);
        endcase
        vif.master_cb.wvalid <= 1;
        @(vif.master_cb iff vif.master_cb.wready === 1'b1);
      end
      vif.master_cb.wvalid <= 0;
      vif.master_cb.wlast  <= 0;
    end
  endtask

  // Response toi sequence sau vung NBA cua time slot nay, nen cac
  // monitor (gui cung handshake do sau #0) va uvm_reg_predictor noi vao
  // chung da xu ly xong: register sequence doc mirror ngay sau
  // write() se thay gia tri da predict.
  virtual task send_response_after_monitors(axi_seq_item item);
    fork
      automatic axi_seq_item it = item;
      begin uvm_wait_for_nba_region(); send_response(it); end
    join_none
  endtask

  function void send_response(axi_seq_item item);
    item.set_id_info(item); // giu UVM id
    if (item.get_transaction_id() != -1) seq_item_port.put_response(item);
    else                                 rsp_port.write(item);
  endfunction

  // Back-pressure ngau nhien: READY xuong thap voi xac suat pct% (pct = 0: luon ready)
  // roi giu thap 1..ready_stall_max chu ky (stall: so chu ky con phai giu)
  function bit ready_value(int pct, ref int unsigned stall);
    if (stall > 0) begin
      stall--;
      return 1'b0;
    end
    if (pct <= 0) return 1'b1;
    if ($urandom_range(1, 100) > pct) return 1'b1;
    if (cfg.ready_stall_max > 1) stall = $urandom_range(0, cfg.ready_stall_max - 1);
    return 1'b0;
  endfunction

  // Ben nhan duoc doi VALID roi moi bat READY (A3.2.1). Boc lai sau moi
  // handshake theo ready_after_valid_pct: khi do READY giu THAP cho toi khi thay VALID,
  // nen slave nao de VALID phu thuoc READY (A3.3.1 cam) se bi ket.
  function bit wait_for_valid();
    return cfg.ready_after_valid_pct > 0 && $urandom_range(1, 100) <= cfg.ready_after_valid_pct;
  endfunction

  // Chi so item outstanding cu nhat co ID nay, hoac 0 (cu nhat) neu khong co cai nao khop
  function int find_by_id(ref axi_seq_item q[$], input bit [AXI_MAX_ID_WIDTH-1:0] id);
    foreach (q[i]) if (q[i].id == id) return i;
    return 0;
  endfunction

  // Response ghi: nhieu lenh ghi outstanding, ghep theo BID (an toan voi thu tu bat ky)
  virtual task b_thread();
    axi_seq_item item;
    bit          wv, hs;
    forever begin
      b_mbx.get(item);
      wr_outstanding.push_back(item);
      wv = wait_for_valid();
      bready_q = wv ? 1'b0 : ready_value(cfg.bready_backpressure_pct, b_stall);
      vif.master_cb.bready <= bready_q;
      while (wr_outstanding.size() > 0) begin
        @(vif.master_cb);
        while (b_mbx.try_get(item)) wr_outstanding.push_back(item);
        hs = (vif.master_cb.bvalid === 1'b1 && bready_q);
        if (hs) begin
          int idx = find_by_id(wr_outstanding, cfg.mask_id(vif.master_cb.bid));
          item = wr_outstanding[idx];
          wr_outstanding.delete(idx);
          item.resp.push_back(axi_resp_e'(vif.master_cb.bresp));
          `uvm_info("DRV_B", $sformatf("BRESP=%0d BID=%0d for write addr=0x%0h", vif.master_cb.bresp, cfg.mask_id(vif.master_cb.bid), item.addr), UVM_HIGH)
          wr_slots.put(1);
          send_response_after_monitors(item);
          wv = wait_for_valid();       // response tiep theo lai co the duoc doi
        end
        // dang doi VALID: chi READY khi BVALID thay o canh nay van dang cho
        if (wv) bready_q = (vif.master_cb.bvalid === 1'b1 && !hs) ? ready_value(cfg.bready_backpressure_pct, b_stall) : 1'b0;
        else    bready_q = ready_value(cfg.bready_backpressure_pct, b_stall);
        vif.master_cb.bready <= bready_q;
      end
      bready_q = 0;
      vif.master_cb.bready <= 0;
    end
  endtask

  virtual task ar_thread();
    axi_seq_item item;
    forever begin
      ar_mbx.get(item);
      repeat (item.delay) @(vif.master_cb);
      fix_region(item);
      vif.master_cb.araddr   <= item.addr;
      vif.master_cb.arid     <= item.id;
      vif.master_cb.arlen    <= item.len;
      vif.master_cb.arsize   <= item.size;
      vif.master_cb.arburst  <= item.burst;
      vif.master_cb.arlock   <= item.lock;
      vif.master_cb.arcache  <= item.cache;
      vif.master_cb.arprot   <= item.prot;
      vif.master_cb.arqos    <= item.qos;
      vif.master_cb.arregion <= item.region;
      vif.master_cb.aruser   <= item.user;
      vif.master_cb.arvalid  <= 1;
      @(vif.master_cb iff vif.master_cb.arready === 1'b1);
      vif.master_cb.arvalid  <= 0;
    end
  endtask

  // Du lieu doc: nhieu lenh doc outstanding, ghep theo RID; chap nhan xong khong
  // theo thu tu va xen ke du lieu doc giua cac ID
  virtual task r_thread();
    axi_seq_item item;
    bit          wv, hs;
    forever begin
      r_mbx.get(item);
      item.data.delete();
      item.resp.delete();
      rd_outstanding.push_back(item);
      wv = wait_for_valid();
      rready_q = wv ? 1'b0 : ready_value(cfg.rready_backpressure_pct, r_stall);
      vif.master_cb.rready <= rready_q;
      while (rd_outstanding.size() > 0) begin
        @(vif.master_cb);
        while (r_mbx.try_get(item)) begin
          item.data.delete();
          item.resp.delete();
          rd_outstanding.push_back(item);
        end
        hs = (vif.master_cb.rvalid === 1'b1 && rready_q);
        if (hs) begin
          int idx = find_by_id(rd_outstanding, cfg.mask_id(vif.master_cb.rid));
          item = rd_outstanding[idx];
          item.data.push_back(vif.master_cb.rdata);
          item.resp.push_back(axi_resp_e'(vif.master_cb.rresp));
          if (vif.master_cb.rlast === 1'b1) begin
            rd_outstanding.delete(idx);
            `uvm_info("DRV_R", $sformatf("RLAST RID=%0d for read addr=0x%0h (%0d beats)", cfg.mask_id(vif.master_cb.rid), item.addr, item.data.size()), UVM_HIGH)
            rd_slots.put(1);
            send_response_after_monitors(item);
          end
          wv = wait_for_valid();       // beat tiep theo lai co the duoc doi
        end
        if (wv) rready_q = (vif.master_cb.rvalid === 1'b1 && !hs) ? ready_value(cfg.rready_backpressure_pct, r_stall) : 1'b0;
        else    rready_q = ready_value(cfg.rready_backpressure_pct, r_stall);
        vif.master_cb.rready <= rready_q;
      end
      rready_q = 0;
      vif.master_cb.rready <= 0;
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    if (n_injected > 0 || n_aborted > 0)
      `uvm_info(get_type_name(), $sformatf("injected violations=%0d, transactions aborted by reset=%0d",
                n_injected, n_aborted), UVM_NONE)
  endfunction

endclass : axi_master_driver

`endif // AXI_MASTER_DRIVER_SV
