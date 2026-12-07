// Cau hinh environment AHB.

`ifndef AHB_ENV_CFG_SV
`define AHB_ENV_CFG_SV

class ahb_env_cfg extends uvm_object;
  `uvm_object_utils(ahb_env_cfg)

  // Topology
  int unsigned num_masters = 1;
  int unsigned num_slaves  = 1;

  // Tham so giao thuc va bus
  int unsigned addr_width  = 32;
  int unsigned data_width  = `AHB_IF_DATA_WIDTH;

  // Bat/tat component
  bit has_scoreboard   = 1;
  bit has_coverage     = 1;
  bit has_checker      = 1;
  bit has_perf_monitor = 1;

  // Chinh sach scoreboard
  bit expect_okay_resp = 1;  // response ERROR duoc bao la loi

  // Chong treo (timeout)
  time watchdog_timeout = 10ms;

  // Cau hinh tung agent
  ahb_agent_cfg master_cfg[];
  ahb_agent_cfg slave_cfg[];

  function new(string name = "ahb_env_cfg");
    super.new(name);
  endfunction

  // Tao cau hinh cho cac agent (mac dinh master active, slave passive, tuc la
  // slave tren bus la RTL). Truyen so am thi giu num_masters / num_slaves
  // nhu da gan.
  virtual function void configure(int m_count = -1, int s_count = -1);
    if (m_count >= 0) num_masters = m_count;
    if (s_count >= 0) num_slaves  = s_count;
    master_cfg = new[num_masters];
    slave_cfg  = new[num_slaves];
    foreach (master_cfg[i]) begin
      master_cfg[i] = ahb_agent_cfg::type_id::create($sformatf("master_cfg_%0d", i));
      master_cfg[i].agent_id   = i;
      master_cfg[i].is_active  = UVM_ACTIVE;
      master_cfg[i].addr_width = addr_width;
      master_cfg[i].data_width = data_width;
      master_cfg[i].vif_name   = $sformatf("ahb_vif_%0d", i);
    end
    foreach (slave_cfg[i]) begin
      slave_cfg[i] = ahb_agent_cfg::type_id::create($sformatf("slave_cfg_%0d", i));
      slave_cfg[i].agent_id   = i;
      slave_cfg[i].is_active  = UVM_PASSIVE;
      slave_cfg[i].addr_width = addr_width;
      slave_cfg[i].data_width = data_width;
      slave_cfg[i].vif_name   = $sformatf("ahb_vif_%0d", i);
    end
  endfunction
endclass : ahb_env_cfg

`endif // AHB_ENV_CFG_SV
