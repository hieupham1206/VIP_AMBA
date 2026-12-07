`ifndef AXI_COVERAGE_SV
`define AXI_COVERAGE_SV

// Functional coverage AXI, lay mau tu monitor (moi item la mot burst).
// Bin theo cau hinh do axi_env dat truoc build_phase
// (data_width, id_width, AXI4 / AXI4-Lite), va cac to hop ma dac ta
// cam deu bi loai ra, nen bin nao cung dat duoc tren bus da cau hinh
// va so % bao ra la muc dong coverage that.
//   AXI4:      cg_axi_trans, cg_axi_addr, cg_axi_timing, cg_axi_attr,
//              cg_unaligned_transfers
//   AXI4-Lite: cg_axi_lite (khong co burst, size va exclusive access)
class axi_coverage extends uvm_subscriber #(axi_seq_item);

  `uvm_component_utils(axi_coverage)

  // Cau hinh (config_db "cov_data_width" / "cov_id_width" / "cov_protocol", axi_env dat
  // truoc khi tao collector)
  int unsigned   data_width = `AXI_IF_DATA_WIDTH;
  int unsigned   id_width   = 4;
  axi_protocol_e protocol   = AXI4;

  // Gia tri lay mau
  axi_seq_item item;
  int unsigned strb_kind;   // ghi: 0 moi beat bat het lane, 1 co lane tat, 2 co beat khong co lane nao
  int unsigned resp_v;
  int unsigned page_pos;    // 0 dau trang 4KB, 1 o giua, 2 trong 256 byte cuoi
  bit          unaligned;

  covergroup cg_axi_trans (int max_size, int max_id);
    option.per_instance = 1;
    cp_trans_type: coverpoint item.direction { bins read = {AXI_READ}; bins write = {AXI_WRITE}; }
    cp_burst: coverpoint item.burst {
      bins fixed = {AXI_BURST_FIXED}; bins incr = {AXI_BURST_INCR}; bins wrap = {AXI_BURST_WRAP};
    }
    cp_size: coverpoint item.size { bins size[] = {[0:max_size]}; }
    cp_len: coverpoint item.len {
      bins single = {0}; bins short_len = {[1:3]}; bins mid_len = {[4:15]}; bins long_len = {[16:255]};
    }
    cp_id:   coverpoint item.id { bins id[] = {[0:max_id]}; }
    cp_lock: coverpoint item.lock { bins normal = {AXI_LOCK_NORMAL}; bins exclusive = {AXI_LOCK_EXCLUSIVE}; }
    cp_resp: coverpoint resp_v {
      bins okay = {AXI_RESP_OKAY}; bins exokay = {AXI_RESP_EXOKAY}; bins slverr = {AXI_RESP_SLVERR}; bins decerr = {AXI_RESP_DECERR};
    }
    cp_strb: coverpoint strb_kind iff (item.direction == AXI_WRITE) {
      bins full = {0}; bins sparse = {1}; bins empty_beat = {2};
    }
    cx_type_burst: cross cp_trans_type, cp_burst;
    cx_type_size:  cross cp_trans_type, cp_size;
    cx_type_len:   cross cp_trans_type, cp_len;
    // A3.4.1: burst FIXED va WRAP toi da 16 beat, burst WRAP it nhat 2
    cx_burst_len:  cross cp_burst, cp_len {
      ignore_bins too_long    = binsof(cp_burst) intersect {AXI_BURST_FIXED, AXI_BURST_WRAP} && binsof(cp_len.long_len);
      ignore_bins wrap_single = binsof(cp_burst) intersect {AXI_BURST_WRAP} && binsof(cp_len.single);
    }
    cx_burst_size: cross cp_burst, cp_size;
    cx_type_lock:  cross cp_trans_type, cp_lock;
    // EXOKAY chi dung de tra loi exclusive access
    cx_lock_resp:  cross cp_lock, cp_resp {
      ignore_bins exokay_normal = binsof(cp_lock.normal) && binsof(cp_resp.exokay);
    }
  endgroup

  covergroup cg_axi_addr;
    option.per_instance = 1;
    cp_align: coverpoint unaligned { bins aligned = {0}; bins unaligned = {1}; }
    cp_page:  coverpoint page_pos  { bins page_start = {0}; bins page_middle = {1}; bins page_end = {2}; }
    cx_align_page: cross cp_align, cp_page;
  endgroup

  covergroup cg_axi_timing;
    option.per_instance = 1;
    cp_trans_type: coverpoint item.direction { bins read = {AXI_READ}; bins write = {AXI_WRITE}; }
    cp_delay: coverpoint item.delay {   // so chu ky khong co VALID truoc handshake dia chi
      bins back2back = {0}; bins short_gap = {[1:3]}; bins mid_gap = {[4:7]}; bins long_gap = {[8:$]};
    }
    cp_resp_delay: coverpoint item.resp_delay {   // WLAST / AR toi B / beat R dau tien
      bins fast = {[0:1]}; bins short_lat = {[2:4]}; bins mid_lat = {[5:15]}; bins long_lat = {[16:$]};
    }
    cx_type_resp_delay: cross cp_trans_type, cp_resp_delay;
  endgroup

  covergroup cg_axi_attr;
    option.per_instance = 1;
    cp_qos:    coverpoint item.qos    { bins qos_0 = {0}; bins qos_other = {[1:15]}; }
    cp_region: coverpoint item.region { bins region_0 = {0}; bins region_other = {[1:15]}; }
    cp_cache:  coverpoint item.cache  { bins device = {[0:1]}; bins normal_noncacheable = {[2:3]}; bins cacheable = {[4:15]}; }
    cp_prot:   coverpoint item.prot   { bins prot[] = {[0:7]}; }
  endgroup

  covergroup cg_unaligned_transfers (int max_size);
    option.per_instance = 1;
    cp_size: coverpoint item.size { bins size[] = {[1:max_size]}; }
    cp_unaligned: coverpoint unaligned { bins aligned = {0}; bins unaligned = {1}; }
    cx_size_unaligned: cross cp_size, cp_unaligned;
  endgroup

  covergroup cg_axi_lite;
    option.per_instance = 1;
    cp_trans_type: coverpoint item.direction { bins read = {AXI_READ}; bins write = {AXI_WRITE}; }
    cp_resp: coverpoint resp_v { bins okay = {AXI_RESP_OKAY}; bins slverr = {AXI_RESP_SLVERR}; bins decerr = {AXI_RESP_DECERR}; }
    cp_strb: coverpoint strb_kind iff (item.direction == AXI_WRITE) { bins full = {0}; bins sparse = {1}; bins empty = {2}; }
    cp_prot: coverpoint item.prot { bins prot[] = {[0:7]}; }
    cx_type_resp: cross cp_trans_type, cp_resp;
  endgroup

  // covergroup nhung ben trong duoc tao trong new(): nen doc cau hinh o day
  function new(string name, uvm_component parent);
    int max_size, max_id;
    super.new(name, parent);
    void'(uvm_config_db#(int unsigned)::get(this, "", "cov_data_width", data_width));
    void'(uvm_config_db#(int unsigned)::get(this, "", "cov_id_width", id_width));
    void'(uvm_config_db#(axi_protocol_e)::get(this, "", "cov_protocol", protocol));
    max_size = $clog2(data_width / 8);
    max_id   = (id_width >= 4) ? 15 : (1 << id_width) - 1;
    if (protocol == AXI4_LITE) begin
      cg_axi_lite = new();
      cg_axi_lite.set_inst_name({get_full_name(), ".cg_axi_lite"});
    end else begin
      cg_axi_trans  = new(max_size, max_id);
      cg_axi_addr   = new();
      cg_axi_timing = new();
      cg_axi_attr   = new();
      cg_unaligned_transfers = new(max_size);
      cg_axi_trans.set_inst_name({get_full_name(), ".cg_axi_trans"});
      cg_axi_addr.set_inst_name({get_full_name(), ".cg_axi_addr"});
      cg_axi_timing.set_inst_name({get_full_name(), ".cg_axi_timing"});
      cg_axi_attr.set_inst_name({get_full_name(), ".cg_axi_attr"});
      cg_unaligned_transfers.set_inst_name({get_full_name(), ".cg_unaligned_transfers"});
    end
  endfunction

  virtual function void write(axi_seq_item t);
    int unsigned bus_bytes = data_width / 8;
    if (t.aborted) return;   // lenh ghi bi reset cat ngang
    item = t;
    resp_v    = (t.resp.size() > 0) ? t.resp[0] : AXI_RESP_OKAY;
    unaligned = (t.addr % (1 << t.size)) != 0;
    page_pos  = (t.addr[11:0] < 12'h100) ? 0 : (t.addr[11:0] >= 12'hF00) ? 2 : 1;
    strb_kind = 0;
    if (t.direction == AXI_WRITE) begin
      foreach (t.strb[i]) begin
        bit [AXI_MAX_ADDR_WIDTH-1:0] ba = t.get_beat_addr(i);
        int unsigned lo = ba % bus_bytes;
        int unsigned hi = ((ba / (1 << t.size)) * (1 << t.size)) % bus_bytes + (1 << t.size) - 1;
        bit [AXI_MAX_STRB_WIDTH-1:0] lanes = '0;
        for (int l = lo; l <= hi && l < bus_bytes; l++) lanes[l] = 1'b1;
        if ((t.strb[i] & lanes) == '0) strb_kind = 2;
        else if ((t.strb[i] & lanes) != lanes && strb_kind == 0) strb_kind = 1;
      end
    end
    if (protocol == AXI4_LITE) cg_axi_lite.sample();
    else begin
      cg_axi_trans.sample();
      cg_axi_addr.sample();
      cg_axi_timing.sample();
      cg_axi_attr.sample();
      if (t.size > 0) cg_unaligned_transfers.sample();
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (protocol == AXI4_LITE)
      `uvm_info(get_type_name(), $sformatf("[COV] cg_axi_lite            %6.2f%%", cg_axi_lite.get_inst_coverage()), UVM_LOW)
    else begin
      `uvm_info(get_type_name(), $sformatf("[COV] cg_axi_trans           %6.2f%%", cg_axi_trans.get_inst_coverage()), UVM_LOW)
      `uvm_info(get_type_name(), $sformatf("[COV] cg_axi_addr            %6.2f%%", cg_axi_addr.get_inst_coverage()), UVM_LOW)
      `uvm_info(get_type_name(), $sformatf("[COV] cg_axi_timing          %6.2f%%", cg_axi_timing.get_inst_coverage()), UVM_LOW)
      `uvm_info(get_type_name(), $sformatf("[COV] cg_axi_attr            %6.2f%%", cg_axi_attr.get_inst_coverage()), UVM_LOW)
      `uvm_info(get_type_name(), $sformatf("[COV] cg_unaligned_transfers %6.2f%%", cg_unaligned_transfers.get_inst_coverage()), UVM_LOW)
    end
  endfunction

endclass : axi_coverage

`endif
