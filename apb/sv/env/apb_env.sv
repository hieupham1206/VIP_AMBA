// Environment APB.

`ifndef APB_ENV_SV
`define APB_ENV_SV

class apb_env extends uvm_env;

  `uvm_component_utils(apb_env)

  apb_env_cfg           cfg;
  apb_master_agent      master_agt[];
  apb_slave_agent       slave_agt[];
  apb_virtual_sequencer vsqr;
  apb_scoreboard        scoreboard;
  apb_coverage          coverage;
  apb_protocol_checker  protocol_checker[];
  apb_perf_monitor      perf_mon;

  function new(string name = "apb_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    apb_agent_cfg chk_cfg[$];
    super.build_phase(phase);
    // Cai bo bat loi mong doi neu co +VIP_EXPECT / vip_expect
    vip_expect_monitor::install(this);

    if (!uvm_config_db#(apb_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "apb_env_cfg not found in config_db")

    // Hanh vi slave do test dat cho moi environment cua testbench
    // (config db, scope "*", cung ten trong ca ba VIP): wait state /
    // do tre response cua slave active, ti le % response loi
    // (khi do scoreboard se coi response loi la mong doi)
    begin
      int unsigned v;
      if (uvm_config_db#(int unsigned)::get(this, "", "vip_slave_max_delay", v))
        foreach (cfg.slave_cfg[i]) if (cfg.slave_cfg[i].is_active == UVM_ACTIVE) cfg.slave_cfg[i].max_resp_delay = v;
      if (uvm_config_db#(int unsigned)::get(this, "", "vip_slave_err_pct", v) && v > 0) begin
        foreach (cfg.slave_cfg[i]) if (cfg.slave_cfg[i].is_active == UVM_ACTIVE) cfg.slave_cfg[i].err_inject_pct = v;
        cfg.expect_okay_resp = 0;
      end
    end

    // Cac agent (interface cua tung agent duoc resolve o day, trong scope cua no)
    master_agt = new[cfg.num_masters];
    foreach (master_agt[i]) begin
      cfg.master_cfg[i].apb_version = cfg.apb_version;
      uvm_config_db#(apb_agent_cfg)::set(this, $sformatf("master_agt[%0d]*", i), "cfg", cfg.master_cfg[i]);
      master_agt[i] = apb_master_agent::type_id::create($sformatf("master_agt[%0d]", i), this);
      void'(cfg.master_cfg[i].resolve_vif(master_agt[i]));
    end
    slave_agt = new[cfg.num_slaves];
    foreach (slave_agt[i]) begin
      cfg.slave_cfg[i].apb_version = cfg.apb_version;
      uvm_config_db#(apb_agent_cfg)::set(this, $sformatf("slave_agt[%0d]*", i), "cfg", cfg.slave_cfg[i]);
      slave_agt[i] = apb_slave_agent::type_id::create($sformatf("slave_agt[%0d]", i), this);
      void'(cfg.slave_cfg[i].resolve_vif(slave_agt[i]));
    end

    vsqr = apb_virtual_sequencer::type_id::create("vsqr", this);

    if (cfg.has_scoreboard) begin
      scoreboard = apb_scoreboard::type_id::create("scoreboard", this);
      scoreboard.bus_bytes        = cfg.data_width / 8;
      scoreboard.expect_okay_resp = cfg.expect_okay_resp;
      scoreboard.apb3             = (cfg.apb_version == APB3);
    end

    if (cfg.has_coverage) begin
      // bin coverage theo cau hinh bus
      uvm_config_db#(bit)::set(this, "coverage", "cov_apb4", cfg.apb_version == APB4);
      uvm_config_db#(int unsigned)::set(this, "coverage", "cov_data_width", cfg.data_width);
      coverage = apb_coverage::type_id::create("coverage", this);
    end

    // ----- Moi bus rieng co mot protocol checker: moi bus master, cong them bus slave
    //       nao khong trung voi bus master (vi du phia APB cua mot bridge) -----
    if (cfg.has_checker) begin
      foreach (cfg.master_cfg[i]) chk_cfg.push_back(cfg.master_cfg[i]);
      foreach (cfg.slave_cfg[i]) begin
        bit shared = 0;
        foreach (cfg.master_cfg[j]) if (cfg.master_cfg[j].vif == cfg.slave_cfg[i].vif) shared = 1;
        if (!shared && cfg.slave_cfg[i].vif != null) chk_cfg.push_back(cfg.slave_cfg[i]);
      end
      protocol_checker = new[chk_cfg.size()];
      foreach (protocol_checker[i]) begin
        uvm_config_db#(apb_agent_cfg)::set(this, $sformatf("protocol_checker[%0d]", i), "cfg", chk_cfg[i]);
        protocol_checker[i] = apb_protocol_checker::type_id::create($sformatf("protocol_checker[%0d]", i), this);
      end
    end

    if (cfg.has_perf_monitor) begin
      perf_mon = apb_perf_monitor::type_id::create("perf_mon", this);
      perf_mon.vif       = (cfg.num_masters > 0) ? cfg.master_cfg[0].vif : cfg.slave_cfg[0].vif;
      perf_mon.bus_bytes = cfg.data_width / 8;
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    // Assertion cua interface bat/tat theo protocol checker
    if (!cfg.has_checker) begin
      foreach (cfg.master_cfg[i]) if (cfg.master_cfg[i].vif != null) cfg.master_cfg[i].vif.sva_en = 0;
      foreach (cfg.slave_cfg[i])  if (cfg.slave_cfg[i].vif  != null) cfg.slave_cfg[i].vif.sva_en  = 0;
    end

    // SVA muc interface theo phien ban giao thuc da cau hinh
    foreach (cfg.master_cfg[i]) if (cfg.master_cfg[i].vif != null) cfg.master_cfg[i].vif.sva_apb4 = (cfg.apb_version == APB4);
    foreach (cfg.slave_cfg[i])  if (cfg.slave_cfg[i].vif  != null) cfg.slave_cfg[i].vif.sva_apb4  = (cfg.apb_version == APB4);
    foreach (cfg.master_cfg[i]) if (cfg.master_cfg[i].vif != null) cfg.master_cfg[i].vif.sva_pstrb_read_zero = cfg.master_cfg[i].chk_pstrb_read_zero;
    foreach (cfg.slave_cfg[i])  if (cfg.slave_cfg[i].vif  != null) cfg.slave_cfg[i].vif.sva_pstrb_read_zero  = cfg.slave_cfg[i].chk_pstrb_read_zero;

    vsqr.master_sqr = new[cfg.num_masters];
    foreach (master_agt[i]) vsqr.master_sqr[i] = master_agt[i].sequencer;
    vsqr.slave_sqr = new[cfg.num_slaves];
    foreach (slave_agt[i]) vsqr.slave_sqr[i] = slave_agt[i].sequencer;

    foreach (master_agt[i]) begin
      if (cfg.has_scoreboard) master_agt[i].ap.connect(scoreboard.master_export);
      if (cfg.has_coverage)   master_agt[i].ap.connect(coverage.analysis_export);
    end
    if (cfg.num_masters == 0)
      foreach (slave_agt[i]) begin
        if (cfg.has_scoreboard) slave_agt[i].ap.connect(scoreboard.master_export);
        if (cfg.has_coverage)   slave_agt[i].ap.connect(coverage.analysis_export);
      end
    // Monitor slave cung cap du lieu de scoreboard ghep cap master/slave. Neu mot so slave
    // nam tren bus rieng (sau decoder, interconnect hoac bridge) thi chi ghep cac slave do:
    // agent slave tren bus master se bao lai dung cac transfer da thay.
    if (cfg.num_masters > 0 && cfg.has_scoreboard) begin
      bit behind[] = new[cfg.num_slaves];
      bit any_behind = 0;
      foreach (cfg.slave_cfg[i]) begin
        behind[i] = 1;
        foreach (cfg.master_cfg[j]) if (cfg.master_cfg[j].vif == cfg.slave_cfg[i].vif) behind[i] = 0;
        if (behind[i]) any_behind = 1;
      end
      foreach (slave_agt[i]) if (behind[i] || !any_behind) slave_agt[i].ap.connect(scoreboard.slave_export);
    end
  endfunction

  // Watchdog cua mo phong. Do tre tinh theo time unit cua package nay,
  // cung don vi da dung khi gan cfg.watchdog_timeout, nen 10ms la dung
  // 10ms (uvm_top.set_timeout() se hieu lai gia tri tho theo time unit
  // cua uvm_pkg).
  virtual task run_phase(uvm_phase phase);
    super.run_phase(phase);
    fork begin
      #(cfg.watchdog_timeout);
      `uvm_fatal("WATCHDOG", $sformatf("Simulation watchdog expired (%0t) - probable hang", cfg.watchdog_timeout))
    end join_none
  endtask
endclass : apb_env

`endif // APB_ENV_SV
