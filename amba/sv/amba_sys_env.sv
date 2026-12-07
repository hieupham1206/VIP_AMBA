// Environment cua he AMBA mo ta boi amba_sys_cfg.

`ifndef AMBA_SYS_ENV_SV
`define AMBA_SYS_ENV_SV

// Virtual sequencer: moi port mot phan tu (null khi port khong co
// sequencer loai do)
class amba_sys_vsqr extends uvm_sequencer;
  `uvm_component_utils(amba_sys_vsqr)

  amba_sys_cfg         cfg;
  axi_master_sequencer axi_sqr[];
  ahb_master_sequencer ahb_sqr[];
  apb_master_sequencer apb_sqr[];
  axi_slave_sequencer  axi_slv_sqr[];
  ahb_slave_sequencer  ahb_slv_sqr[];
  apb_slave_sequencer  apb_slv_sqr[];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass : amba_sys_vsqr

class amba_sys_env extends uvm_env;
  `uvm_component_utils(amba_sys_env)

  amba_sys_cfg        cfg;
  axi_env             axi_e[];     // danh chi so theo port (null voi giao thuc khac)
  ahb_env             ahb_e[];
  apb_env             apb_e[];
  amba_sys_vsqr       vsqr;
  amba_sys_scoreboard scoreboard;
  amba_axi_adapter    axi_adp[];
  amba_ahb_adapter    ahb_adp[];
  amba_apb_adapter    apb_adp[];
  amba_sys_perf       perf;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    int unsigned n;
    super.build_phase(phase);
    if (cfg == null && !uvm_config_db#(amba_sys_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "amba_sys_cfg not set")
    n = cfg.ports.size();
    if (n == 0) `uvm_fatal(get_type_name(), "amba_sys_cfg has no port")
    `uvm_info(get_type_name(), cfg.convert2string(), UVM_LOW)

    axi_e = new[n];  ahb_e = new[n];  apb_e = new[n];
    axi_adp = new[n];  ahb_adp = new[n];  apb_adp = new[n];
    foreach (cfg.ports[i]) begin
      amba_port_cfg p = cfg.ports[i];
      string        en = {p.name, "_env"};
      case (p.proto)
        AMBA_AXI: begin
          p.axi.has_perf_monitor = p.perf;
          uvm_config_db#(axi_env_cfg)::set(this, en, "cfg", p.axi);
          axi_e[i] = axi_env::type_id::create(en, this);
        end
        AMBA_AHB: begin
          p.ahb.has_perf_monitor = p.perf;
          uvm_config_db#(ahb_env_cfg)::set(this, en, "cfg", p.ahb);
          ahb_e[i] = ahb_env::type_id::create(en, this);
        end
        AMBA_APB: begin
          p.apb.has_perf_monitor = p.perf;
          uvm_config_db#(apb_env_cfg)::set(this, en, "cfg", p.apb);
          apb_e[i] = apb_env::type_id::create(en, this);
        end
      endcase
    end

    vsqr = amba_sys_vsqr::type_id::create("vsqr", this);
    vsqr.cfg = cfg;

    if (cfg.has_perf) begin
      perf = amba_sys_perf::type_id::create("perf", this);
      perf.cfg = cfg;
      perf.env = this;
    end

    if (cfg.has_scoreboard) begin
      scoreboard = amba_sys_scoreboard::type_id::create("scoreboard", this);
      scoreboard.cfg = cfg;
      foreach (cfg.ports[i]) begin
        amba_port_cfg p = cfg.ports[i];
        string        an = {p.name, "_adp"};
        if (p.role == AMBA_MONITOR) continue;
        case (p.proto)
          AMBA_AXI: begin
            axi_adp[i] = amba_axi_adapter::type_id::create(an, this);
            axi_adp[i].sb = scoreboard;  axi_adp[i].port = i;
          end
          AMBA_AHB: begin
            ahb_adp[i] = amba_ahb_adapter::type_id::create(an, this);
            ahb_adp[i].sb = scoreboard;  ahb_adp[i].port = i;  ahb_adp[i].bus_bytes = p.data_bytes();
          end
          AMBA_APB: begin
            apb_adp[i] = amba_apb_adapter::type_id::create(an, this);
            apb_adp[i].sb = scoreboard;  apb_adp[i].port = i;  apb_adp[i].bus_bytes = p.data_bytes();
            apb_adp[i].apb3 = (p.apb.apb_version == APB3);
          end
        endcase
      end
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    int unsigned n = cfg.ports.size();
    super.connect_phase(phase);
    // cua so bang thong cua tung performance monitor
    foreach (cfg.ports[i]) begin
      if (axi_e[i] != null && axi_e[i].perf_mon != null) axi_e[i].perf_mon.stats.window = cfg.perf_window;
      if (ahb_e[i] != null && ahb_e[i].perf_mon != null) ahb_e[i].perf_mon.stats.window = cfg.perf_window;
      if (apb_e[i] != null && apb_e[i].perf_mon != null) apb_e[i].perf_mon.stats.window = cfg.perf_window;
    end
    vsqr.axi_sqr = new[n];  vsqr.ahb_sqr = new[n];  vsqr.apb_sqr = new[n];
    vsqr.axi_slv_sqr = new[n];  vsqr.ahb_slv_sqr = new[n];  vsqr.apb_slv_sqr = new[n];
    foreach (cfg.ports[i]) begin
      amba_port_cfg p = cfg.ports[i];
      case (p.proto)
        AMBA_AXI: begin
          if (p.is_master()) begin
            vsqr.axi_sqr[i] = axi_e[i].master_agt[0].sequencer;
            if (axi_adp[i] != null) axi_e[i].master_agt[0].ap.connect(axi_adp[i].analysis_export);
          end else begin
            vsqr.axi_slv_sqr[i] = axi_e[i].slave_agt[0].sequencer;
            if (axi_adp[i] != null) axi_e[i].slave_agt[0].ap.connect(axi_adp[i].analysis_export);
          end
        end
        AMBA_AHB: begin
          if (p.is_master()) begin
            vsqr.ahb_sqr[i] = ahb_e[i].master_agt[0].sequencer;
            if (ahb_adp[i] != null) ahb_e[i].master_agt[0].ap.connect(ahb_adp[i].analysis_export);
          end else begin
            vsqr.ahb_slv_sqr[i] = ahb_e[i].slave_agt[0].sequencer;
            if (ahb_adp[i] != null) ahb_e[i].slave_agt[0].ap.connect(ahb_adp[i].analysis_export);
          end
        end
        AMBA_APB: begin
          if (p.is_master()) begin
            vsqr.apb_sqr[i] = apb_e[i].master_agt[0].sequencer;
            if (apb_adp[i] != null) apb_e[i].master_agt[0].ap.connect(apb_adp[i].analysis_export);
          end else begin
            vsqr.apb_slv_sqr[i] = apb_e[i].slave_agt[0].sequencer;
            if (apb_adp[i] != null) apb_e[i].slave_agt[0].ap.connect(apb_adp[i].analysis_export);
          end
        end
      endcase
    end
  endfunction

  // Cac slave APB do mot bridge chon (amba_port_cfg.apb_group): moi slave co mot tin
  // hieu chon va moi transfer chi chon mot slave (IHI 0024C 2.1, 4.1), nen trong nhom
  // chi toi da mot PSELx duoc bat
  virtual task run_phase(uvm_phase phase);
    string groups[$];
    super.run_phase(phase);
    foreach (cfg.ports[i])
      if (cfg.ports[i].proto == AMBA_APB && cfg.ports[i].apb_group != "" && !(cfg.ports[i].apb_group inside {groups}))
        groups.push_back(cfg.ports[i].apb_group);
    foreach (groups[g]) begin
      automatic string gr = groups[g];
      fork check_psel_onehot(gr); join_none
    end
  endtask

  virtual task check_psel_onehot(string gr);
    virtual apb_if vifs[$];
    string         names[$];
    foreach (cfg.ports[i]) begin
      amba_port_cfg p = cfg.ports[i];
      if (p.proto != AMBA_APB || p.apb_group != gr) continue;
      vifs.push_back(p.is_master() ? p.apb.master_cfg[0].vif : p.apb.slave_cfg[0].vif);
      names.push_back(p.name);
    end
    if (vifs.size() < 2) return;
    forever begin
      string sel = "";
      int    n   = 0;
      @(vifs[0].monitor_cb);
      if (vifs[0].PRESETn !== 1'b1) continue;
      foreach (vifs[k])
        if (vifs[k].monitor_cb.PSEL === 1'b1) begin
          n++;
          sel = {sel, (sel == "") ? "" : ",", names[k]};
        end
      if (n > 1)
        `uvm_error("AMBA_SYS", $sformatf("[APB_PSEL_ONEHOT] APB group %s: PSEL of %s asserted together", gr, sel))
    end
  endtask

endclass : amba_sys_env

`endif // AMBA_SYS_ENV_SV
