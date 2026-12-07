// Cau hinh cho mot agent AXI va cho protocol checker tren bus cua no.

`ifndef AXI_AGENT_CFG_SV
`define AXI_AGENT_CFG_SV

class axi_agent_cfg extends uvm_object;

  // Chung cho agent cua ca ba VIP
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  int unsigned   agent_id   = 0;
  virtual axi_if vif;                 // gan truc tiep, hoac tim bang resolve_vif()
  string         vif_name   = "vif";  // key config_db dung khi vif = null
  int unsigned   addr_width = 32;
  int unsigned   data_width = `AXI_IF_DATA_WIDTH;  // phai khop voi tham so cua interface

  // Giao thuc
  axi_protocol_e protocol = AXI4;
  // Do rong ID thuc te cua port duoc noi (<= AXI_ID_WIDTH cua interface). ID
  // chi duoc so tren cac bit nay, nen port RTL hep hon interface
  // (cac bit cao de ho) khong lam sai viec ghep BID/RID.
  int unsigned   id_width = 4;

  // Mo hinh response cua slave active
  int min_resp_delay = 0;          // so chu ky truoc response, random trong [min, max]
  int max_resp_delay = 0;
  int unsigned err_inject_pct = 0; // ti le % transaction duoc tra SLVERR
  // Tiem loi co chu dich: OR cac co axi_err_inject_e (SLVERR/DECERR tren B hoac R,
  // du lieu doc bi sai), sau N transaction tot, co the chi o mot dia chi
  int err_inject_flags   = AXI_ERR_NONE;
  int err_inject_after_n = 0;      // 0 = tu transaction dau tien
  int err_inject_addr    = -1;     // -1 = dia chi bat ky
  bit enable_exclusive       = 1;  // exclusive access monitor
  bit enable_ooo_response    = 0;  // ID khac nhau duoc tra khong theo thu tu (R va B; cung ID thi giu thu tu)
  bit enable_read_interleave = 0;  // xen ke beat du lieu doc cua cac ID khac nhau
  int max_outstanding        = 16; // so lenh doc va so lenh ghi (moi loai) slave giu duoc

  // Master active
  int max_outstanding_wr = 0;      // so lenh ghi da phat nhung chua co B (0 = khong gioi han)
  int max_outstanding_rd = 0;      // so lenh doc chua co RLAST (0 = khong gioi han)
  int bready_backpressure_pct = 0; // ti le % so chu ky BREADY / RREADY bi giu thap
  int rready_backpressure_pct = 0;
  int ready_stall_max = 1;         // moi lan BREADY / RREADY thap keo dai 1..ready_stall_max chu ky
  int wvalid_gap_pct = 0;          // ti le % beat W co 1-2 chu ky WVALID thap phia truoc (master)
  int w_after_aw_pct = 0;          // ti le % burst ghi co beat W dau tien di sau AWVALID 1-2 chu ky
  int ready_after_valid_pct = 0;   // ti le % response B / beat R ma master giu
                                   // BREADY / RREADY thap cho toi khi thay BVALID / RVALID (A3.2.1, A3.3.1)
  int wready_backpressure_pct = 0; // ti le % beat W co mot chu ky WREADY thap phia truoc (slave)

  // Tuy chon cua protocol checker
  bit chk_x_attr = 1;   // kiem tra X/Z tren AxID/AxLOCK/AxCACHE/AxPROT/AxQOS/AxREGION khi co VALID
  bit chk_eos    = 1;   // EOS_*: khong con transaction nao do dang luc ket thuc mo phong
  // Cac rule muc khuyen nghi bao UVM_WARNING tru khi bat strict mode
  // (bit nay, +VIP_STRICT hoac config_db "vip_strict")
  bit strict_rec = 0;
  int unsigned handshake_timeout = 1000;   // *_TIMEOUT: so chu ky VALID duoc phep doi READY (chinh sach liveness cua VIP)
  int unsigned resp_timeout      = 5000;   // B_/R_RESP_TIMEOUT: so chu ky tu AW/AR toi B/R cuoi (0 = tat)

  `uvm_object_utils_begin(axi_agent_cfg)
    `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
    `uvm_field_int(agent_id, UVM_ALL_ON)
    `uvm_field_string(vif_name, UVM_ALL_ON)
    `uvm_field_int(addr_width, UVM_ALL_ON)
    `uvm_field_int(data_width, UVM_ALL_ON)
    `uvm_field_enum(axi_protocol_e, protocol, UVM_ALL_ON)
    `uvm_field_int(id_width, UVM_ALL_ON)
    `uvm_field_int(min_resp_delay, UVM_ALL_ON)
    `uvm_field_int(max_resp_delay, UVM_ALL_ON)
    `uvm_field_int(err_inject_pct, UVM_ALL_ON)
    `uvm_field_int(err_inject_flags, UVM_ALL_ON)
    `uvm_field_int(err_inject_after_n, UVM_ALL_ON)
    `uvm_field_int(err_inject_addr, UVM_ALL_ON)
    `uvm_field_int(enable_exclusive, UVM_ALL_ON)
    `uvm_field_int(enable_ooo_response, UVM_ALL_ON)
    `uvm_field_int(enable_read_interleave, UVM_ALL_ON)
    `uvm_field_int(max_outstanding, UVM_ALL_ON)
    `uvm_field_int(max_outstanding_wr, UVM_ALL_ON)
    `uvm_field_int(max_outstanding_rd, UVM_ALL_ON)
    `uvm_field_int(bready_backpressure_pct, UVM_ALL_ON)
    `uvm_field_int(rready_backpressure_pct, UVM_ALL_ON)
    `uvm_field_int(ready_stall_max, UVM_ALL_ON)
    `uvm_field_int(wvalid_gap_pct, UVM_ALL_ON)
    `uvm_field_int(w_after_aw_pct, UVM_ALL_ON)
    `uvm_field_int(ready_after_valid_pct, UVM_ALL_ON)
    `uvm_field_int(wready_backpressure_pct, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "axi_agent_cfg");
    super.new(name);
  endfunction

  // Interface cua agent: vif neu da gan, neu khong thi vif_name trong config_db, roi "vif"
  function virtual axi_if resolve_vif(uvm_component comp);
    if (vif == null)
      if (!uvm_config_db#(virtual axi_if)::get(comp, "", vif_name, vif))
        void'(uvm_config_db#(virtual axi_if)::get(comp, "", "vif", vif));
    return vif;
  endfunction

  // ID nhu tren bus, chi lay id_width bit (X/Z doc thanh 0)
  function bit [AXI_MAX_ID_WIDTH-1:0] mask_id(logic [AXI_MAX_ID_WIDTH-1:0] id);
    bit [AXI_MAX_ID_WIDTH-1:0] b = id;
    if (id_width >= AXI_MAX_ID_WIDTH) return b;
    return b & ((1 << id_width) - 1);
  endfunction

  // Ham tien loi: tiem loi co chu dich
  function void set_error(axi_err_inject_e err, int after_n = 0, int addr = -1);
    err_inject_flags   = err_inject_flags | err;
    err_inject_after_n = after_n;
    err_inject_addr    = addr;
  endfunction

  function void clear_errors();
    err_inject_flags = AXI_ERR_NONE;
  endfunction

endclass : axi_agent_cfg

`endif // AXI_AGENT_CFG_SV
