// Cau hinh cho mot agent APB va cho protocol checker tren bus cua no.

`ifndef APB_AGENT_CFG_SV
`define APB_AGENT_CFG_SV

class apb_agent_cfg extends uvm_object;

  `uvm_object_utils(apb_agent_cfg)

  // Chung cho agent cua ca ba VIP
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  int unsigned   agent_id   = 0;
  virtual apb_if vif;                 // gan truc tiep, hoac tim bang resolve_vif()
  string         vif_name   = "vif";  // key config_db dung khi vif = null
  int unsigned   addr_width = 32;
  int unsigned   data_width = 32;

  // Giao thuc (environment chep tu apb_env_cfg sang)
  apb_version_e  apb_version = APB4;

  // ---- Vung dia chi: slave tra loi trong vung nay (ngoai vung thi SLVERR khi
  //      has_error_response = 1) va monitor cua no chi bao cac transfer trong vung ----
  bit [APB_MAX_ADDR_WIDTH-1:0] start_addr = 0;
  bit [APB_MAX_ADDR_WIDTH-1:0] end_addr   = 32'hFFFF_FFFF;

  // Mo hinh response cua slave active
  int unsigned   min_resp_delay     = 0;   // so wait state PREADY, random trong [min, max]
  int unsigned   max_resp_delay     = 0;
  int unsigned   err_inject_pct     = 0;   // ti le % transfer duoc tra SLVERR
  bit            has_error_response = 1;   // SLVERR ngoai [start_addr:end_addr]

  // Protocol checker: bat/tat tung rule
  bit chk_paddr_stable           = 1;
  bit chk_pwrite_stable          = 1;
  bit chk_pwdata_stable          = 1;
  bit chk_penable_setup          = 1;
  bit chk_penable_one_cycle      = 1;
  bit chk_psel_before_pen        = 1;
  bit chk_pstrb_read_zero        = 1;
  bit chk_pprot_stable           = 1;
  bit chk_pstrb_stable           = 1;
  bit chk_paddr_alignment        = 1;
  bit chk_no_x_psel              = 1;
  bit chk_no_x_penable           = 1;
  bit chk_no_x_paddr             = 1;
  bit chk_no_x_pwrite            = 1;
  bit chk_no_x_pwdata            = 1;
  bit chk_no_x_prdata            = 1;
  bit chk_no_x_pready            = 1;
  bit chk_no_x_pslverr           = 1;
  bit chk_no_x_pstrb             = 1;
  bit chk_no_x_pprot             = 1;
  bit chk_pready_timeout         = 1;
  bit chk_reset_values           = 1;
  bit chk_pslverr_outside_access = 1;
  bit chk_pslverr_before_pready  = 1;
  bit chk_setup_to_access        = 1;
  bit chk_transfer_aborted       = 1;
  int unsigned pready_timeout    = 100;   // chu ky

  // Cac rule muc khuyen nghi cua IHI 0024 (PSLVERR ngoai chu ky ACCESS cuoi,
  // PADDR khong can) bao UVM_WARNING, tru khi bat strict mode (bit nay,
  // +VIP_STRICT hoac config_db "vip_strict").
  bit strict_rec = 0;

  function new(string name = "apb_agent_cfg");
    super.new(name);
  endfunction

  // Interface cua agent: vif neu da gan, neu khong thi vif_name trong config_db, roi "vif"
  function virtual apb_if resolve_vif(uvm_component comp);
    if (vif == null)
      if (!uvm_config_db#(virtual apb_if)::get(comp, "", vif_name, vif))
        void'(uvm_config_db#(virtual apb_if)::get(comp, "", "vif", vif));
    return vif;
  endfunction

  function bit addr_in_range(bit [APB_MAX_ADDR_WIDTH-1:0] addr);
    return (addr >= start_addr && addr <= end_addr);
  endfunction

endclass : apb_agent_cfg

`endif // APB_AGENT_CFG_SV
