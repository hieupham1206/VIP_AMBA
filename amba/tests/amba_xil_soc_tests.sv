// Cac test cho SoC dung IP Xilinx (amba_xil_soc_tb).

`ifndef AMBA_XIL_SOC_TESTS_SV
`define AMBA_XIL_SOC_TESTS_SV

class amba_xil_soc_test extends amba_sys_base_test;
  `uvm_component_utils(amba_xil_soc_test)

  function new(string name = "amba_xil_soc_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    amba_port_cfg p;
    // cac master (VIP); duong cpu0 khong co tin hieu ID
    void'(cfg.add_axi_port("cpu0", AMBA_MASTER, "", UVM_ACTIVE, .id_width(0)));
    p = cfg.add_ahb_port("dma", AMBA_MASTER);
    p.unmapped_addr = 'h0001_0000;   // ngoai vung 64KB cua MMU (DECERR -> AHB ERROR)
    // cac slave (bo nho VIP)
    void'(cfg.add_axi_port("axi_mem", AMBA_SLAVE, "", UVM_ACTIVE, .id_width(0)));
    void'(cfg.add_ahb_port("ahb_mem", AMBA_SLAVE));
    void'(cfg.add_apb_port("apb_s0",  AMBA_SLAVE, "", UVM_ACTIVE, APB3));
    // cac bus trung gian
    void'(cfg.add_axi_port("axi_rs",  AMBA_MONITOR, "", UVM_PASSIVE, .id_width(0)));
    void'(cfg.add_axi_port("axi_m00", AMBA_MONITOR, "", UVM_PASSIVE, .id_width(0)));
    void'(cfg.add_axi_port("axi_m01", AMBA_MONITOR, "", UVM_PASSIVE, .id_width(0)));
    void'(cfg.add_axi_port("dma_axi", AMBA_MONITOR, "", UVM_PASSIVE, .id_width(4)));
    void'(cfg.add_axi_port("apb_axi", AMBA_MONITOR, "", UVM_PASSIVE, .id_width(0)));

    // address map: cua so crossbar 4KB; bridge AXI->AHB khong ho tro burst narrow
    // va bridge APB la AXI4-Lite / APB3 (truy cap ca word)
    void'(cfg.add_region("xmem",  'h0000_0000, 'h0000_0FFF, "axi_mem", .masters("cpu0")));
    void'(cfg.add_region("xahb",  'h0010_0000, 'h0010_0FFF, "ahb_mem", .masters("cpu0"), .access_bytes(4)));
    void'(cfg.add_region("xapb",  'h0000_2000, 'h0000_21FF, "apb_s0",  .masters("dma"), .access_bytes(4), .max_beats(1)));
  endfunction
endclass : amba_xil_soc_test

class amba_xil_soc_wait_test extends amba_xil_soc_test;
  `uvm_component_utils(amba_xil_soc_wait_test)
  function new(string name = "amba_xil_soc_wait_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_system();
    cfg.port("axi_mem").axi.slave_cfg[0].max_resp_delay = 4;
    cfg.port("ahb_mem").ahb.slave_cfg[0].max_resp_delay = 3;
    cfg.port("apb_s0").apb.slave_cfg[0].max_resp_delay  = 3;
    cfg.port("cpu0").axi.master_cfg[0].bready_backpressure_pct = 30;
    cfg.port("cpu0").axi.master_cfg[0].rready_backpressure_pct = 30;
  endfunction
endclass : amba_xil_soc_wait_test

class amba_xil_soc_perf_test extends amba_xil_soc_test;
  `uvm_component_utils(amba_xil_soc_perf_test)
  function new(string name = "amba_xil_soc_perf_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_system();
    cfg.num_trans = 200;
    cfg.perf_csv  = 1;
    cfg.port("cpu0").max_beats = 16;
    cfg.port("cpu0").streams   = 4;     // toi da 4 transaction dang bay
    cfg.port("axi_mem").axi.slave_cfg[0].min_resp_delay = 2;
    cfg.port("axi_mem").axi.slave_cfg[0].max_resp_delay = 8;
    cfg.port("apb_s0").apb.slave_cfg[0].max_resp_delay  = 4;
  endfunction
endclass : amba_xil_soc_perf_test

// Cac lan chay quet cau hinh tren SoC Xilinx, con lai giong amba_xil_soc_perf_test
//   +XIL_CPU_TARGET=mem|ahb   traffic cua cpu0 chi toi mot cong ra cua crossbar (mac dinh: ca hai)
// Kha nang nhan lenh cua crossbar la tham so cua IP, dat bang -G khi optimise top.
class amba_xil_soc_sweep_test extends amba_xil_soc_perf_test;
  `uvm_component_utils(amba_xil_soc_sweep_test)
  function new(string name = "amba_xil_soc_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    string target = "";
    super.build_system();
    void'($value$plusargs("XIL_CPU_TARGET=%s", target));
    foreach (cfg.regions[i])
      if ((target == "mem" && cfg.regions[i].name == "xahb") ||
          (target == "ahb" && cfg.regions[i].name == "xmem"))
        cfg.regions[i].check_data = 0;     // vung nay khong co cua so traffic
  endfunction

  virtual function void configure_system();
    super.configure_system();
    cfg.perf_csv = 0;
  endfunction
endclass : amba_xil_soc_sweep_test

`endif
