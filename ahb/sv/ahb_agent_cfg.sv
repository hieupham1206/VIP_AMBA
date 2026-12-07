// Cau hinh cho mot agent AHB va cho protocol checker tren bus cua no.

`ifndef AHB_AGENT_CFG_SV
`define AHB_AGENT_CFG_SV

class ahb_agent_cfg extends uvm_object;
  `uvm_object_utils(ahb_agent_cfg)

  // Chung cho agent cua ca ba VIP
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  int unsigned   agent_id   = 0;
  virtual ahb_if vif;                 // gan truc tiep, hoac tim bang resolve_vif()
  string         vif_name   = "vif";  // key config_db dung khi vif = null
  int unsigned   addr_width = 32;
  int unsigned   data_width = `AHB_IF_DATA_WIDTH;

  // Master active
  // IHI 0033A 5.1.3: sau chu ky ERROR dau tien master co the huy address
  // phase dang cho (0, mac dinh: cac beat con lai cua burst bi huy, NONSEQ
  // bi huy se duoc phat lai) hoac tiep tuc burst (1)
  bit            continue_after_error = 0;

  // Mo hinh response cua slave active
  int unsigned   min_resp_delay = 0;  // so wait state (HREADYOUT thap), random trong [min, max]
  int unsigned   max_resp_delay = 0;
  int unsigned   err_inject_pct = 0;  // ti le % transfer duoc tra ERROR hai chu ky

  // Tuy chon cua protocol checker
  bit chk_reset_hready = 1;   // HREADY phai CAO trong reset (HREADYOUT cua slave)
  bit chk_no_x_hresp   = 1;   // HRESP khong bao gio duoc X/Z sau reset
  bit chk_reset_ctrl   = 1;   // address va control o muc hop le (xac dinh) trong reset (IHI 0033A 7.1.2)
  // IHI 0033A 3.5.2: interconnect multi-layer co the cat ngang burst. Bat bit nay
  // tren bus phia sau interconnect do (phia slave), noi BURST_EARLY_TERM khong ap dung.
  bit allow_burst_term = 0;
  int unsigned max_wait_rec = 16;       // HREADY_MAX_WAIT: so wait state moi transfer theo khuyen nghi IHI 0033A 5.1.2
  // Cac rule muc khuyen nghi (HRESP trong reset, IDLE sau chuoi locked) bao
  // UVM_WARNING, tru khi bat strict mode (bit nay, +VIP_STRICT hoac
  // config_db "vip_strict").
  bit strict_rec       = 0;
  int unsigned hready_timeout = 1000;   // HREADY_TIMEOUT: so chu ky HREADY duoc phep giu THAP (chinh sach liveness cua VIP)

  function new(string name = "ahb_agent_cfg");
    super.new(name);
  endfunction

  // Interface cua agent: vif neu da gan, neu khong thi vif_name trong config_db, roi "vif"
  function virtual ahb_if resolve_vif(uvm_component comp);
    if (vif == null)
      if (!uvm_config_db#(virtual ahb_if)::get(comp, "", vif_name, vif))
        void'(uvm_config_db#(virtual ahb_if)::get(comp, "", "vif", vif));
    return vif;
  endfunction
endclass : ahb_agent_cfg

`endif // AHB_AGENT_CFG_SV
