// Cau hinh environment AXI.

`ifndef AXI_ENV_CFG_SV
`define AXI_ENV_CFG_SV

class axi_env_cfg extends uvm_object;

  // Topology
  int unsigned num_masters = 1;
  int unsigned num_slaves  = 1;

  // Tham so giao thuc va bus
  axi_protocol_e protocol   = AXI4;  // AXI4 hoac AXI4_LITE
  int unsigned   addr_width = 32;
  int unsigned   data_width = `AXI_IF_DATA_WIDTH;
  int unsigned   id_width   = 4;

  // Bat/tat component
  bit has_scoreboard   = 1;
  bit has_coverage     = 1;
  bit has_checker      = 1;
  bit has_perf_monitor = 1;

  // Chinh sach scoreboard
  bit expect_okay_resp = 1;  // response SLVERR/DECERR duoc bao la loi
  bit scb_pairing      = 1;  // 0: transaction phia master va phia slave khong tuong ung
                             // mot-mot (co bo doi do rong hoac doi giao thuc o giua); mo hinh
                             // tham chieu phia master van kiem tra du lieu

  // Chong treo (timeout)
  time watchdog_timeout = 10ms;

  // Cau hinh tung agent
  axi_agent_cfg master_cfg[];
  axi_agent_cfg slave_cfg[];

  `uvm_object_utils_begin(axi_env_cfg)
    `uvm_field_int(num_masters, UVM_ALL_ON)
    `uvm_field_int(num_slaves, UVM_ALL_ON)
    `uvm_field_enum(axi_protocol_e, protocol, UVM_ALL_ON)
    `uvm_field_int(addr_width, UVM_ALL_ON)
    `uvm_field_int(data_width, UVM_ALL_ON)
    `uvm_field_int(id_width, UVM_ALL_ON)
    `uvm_field_int(has_scoreboard, UVM_ALL_ON)
    `uvm_field_int(has_coverage, UVM_ALL_ON)
    `uvm_field_int(has_checker, UVM_ALL_ON)
    `uvm_field_int(has_perf_monitor, UVM_ALL_ON)
    `uvm_field_int(expect_okay_resp, UVM_ALL_ON)
    `uvm_field_int(scb_pairing, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "axi_env_cfg");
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
      master_cfg[i] = axi_agent_cfg::type_id::create($sformatf("master_cfg_%0d", i));
      master_cfg[i].agent_id   = i;
      master_cfg[i].is_active  = UVM_ACTIVE;
      master_cfg[i].protocol   = protocol;
      master_cfg[i].addr_width = addr_width;
      master_cfg[i].data_width = data_width;
      master_cfg[i].id_width   = id_width;
    end
    foreach (slave_cfg[i]) begin
      slave_cfg[i] = axi_agent_cfg::type_id::create($sformatf("slave_cfg_%0d", i));
      slave_cfg[i].agent_id   = i;
      slave_cfg[i].is_active  = UVM_PASSIVE;
      slave_cfg[i].protocol   = protocol;
      slave_cfg[i].addr_width = addr_width;
      slave_cfg[i].data_width = data_width;
      slave_cfg[i].id_width   = id_width;
    end
  endfunction

endclass : axi_env_cfg

`endif // AXI_ENV_CFG_SV
