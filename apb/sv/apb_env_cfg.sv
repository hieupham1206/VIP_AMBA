// Cau hinh environment APB.

`ifndef APB_ENV_CFG_SV
`define APB_ENV_CFG_SV

class apb_env_cfg extends uvm_object;

  `uvm_object_utils(apb_env_cfg)

  // Topology
  int unsigned num_masters = 1;
  int unsigned num_slaves  = 1;

  // Tham so giao thuc va bus
  apb_version_e apb_version = APB4;
  int unsigned  addr_width  = 32;
  int unsigned  data_width  = 32;

  // Bat/tat component
  bit has_scoreboard   = 1;
  bit has_coverage     = 1;
  bit has_checker      = 1;
  bit has_perf_monitor = 1;

  // Chinh sach scoreboard
  bit expect_okay_resp = 1;   // response PSLVERR duoc bao la loi

  // Chong treo (timeout)
  time watchdog_timeout = 10ms;

  // Cau hinh tung agent
  apb_agent_cfg master_cfg[];
  apb_agent_cfg slave_cfg[];

  function new(string name = "apb_env_cfg");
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
      master_cfg[i] = apb_agent_cfg::type_id::create($sformatf("master_cfg_%0d", i));
      master_cfg[i].agent_id   = i;
      master_cfg[i].is_active  = UVM_ACTIVE;
      master_cfg[i].addr_width = addr_width;
      master_cfg[i].data_width = data_width;
    end
    foreach (slave_cfg[i]) begin
      slave_cfg[i] = apb_agent_cfg::type_id::create($sformatf("slave_cfg_%0d", i));
      slave_cfg[i].agent_id   = i;
      slave_cfg[i].is_active  = UVM_PASSIVE;
      slave_cfg[i].addr_width = addr_width;
      slave_cfg[i].data_width = data_width;
    end
  endfunction

  // Address map: vung dia chi ma slave tra loi
  function void set_slave_addr_map(int unsigned slave_id,
                                   bit [APB_MAX_ADDR_WIDTH-1:0] start_addr,
                                   bit [APB_MAX_ADDR_WIDTH-1:0] end_addr);
    if (slave_id < num_slaves) begin
      slave_cfg[slave_id].start_addr = start_addr;
      slave_cfg[slave_id].end_addr   = end_addr;
    end else
      `uvm_error("APB_ENV_CFG", $sformatf("Invalid slave_id=%0d (num_slaves=%0d)", slave_id, num_slaves))
  endfunction

  function int get_slave_idx_by_addr(bit [APB_MAX_ADDR_WIDTH-1:0] addr);
    foreach (slave_cfg[i]) if (slave_cfg[i].addr_in_range(addr)) return i;
    return -1;
  endfunction

endclass : apb_env_cfg

`endif // APB_ENV_CFG_SV
