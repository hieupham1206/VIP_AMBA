// Cac test cho SoC dung RTL mo (amba_soc_tb).

`ifndef AMBA_SOC_TESTS_SV
`define AMBA_SOC_TESTS_SV

class amba_soc_test extends amba_sys_base_test;
  `uvm_component_utils(amba_soc_test)

  // CPU nao duoc cap vung o phia AHB / APB, tuc la di qua bridge AXI->AHB
  // (khong CPU nao: sau interconnect AHB bridge bi ket, xem amba_soc_bridge_test)
  string bridge_masters = "";

  function new(string name = "amba_soc_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    // cac master (VIP)
    void'(cfg.add_axi_port("cpu0", AMBA_MASTER));
    void'(cfg.add_axi_port("cpu1", AMBA_MASTER));
    void'(cfg.add_ahb_port("dma",  AMBA_MASTER));
    // diem cuoi: bo nho VIP, va mot bo nho RTL duoc agent passive quan sat
    void'(cfg.add_axi_port("axi_mem", AMBA_SLAVE, "", UVM_ACTIVE, .id_width(5)));   // crossbar them 1 bit ID
    void'(cfg.add_ahb_port("ahb_mem", AMBA_SLAVE));
    void'(cfg.add_apb_port("apb_s0",  AMBA_SLAVE));
    void'(cfg.add_apb_port("apb_s1",  AMBA_SLAVE, "", UVM_PASSIVE));
    cfg.port("apb_s0").apb_group = "apb_mux";   // hai slave cua decoder apb_mux
    cfg.port("apb_s1").apb_group = "apb_mux";
    // cac bus trung gian (kiem tra giao thuc va coverage)
    void'(cfg.add_axi_port("axi_br",  AMBA_MONITOR, "", UVM_PASSIVE, .id_width(5)));
    void'(cfg.add_ahb_port("ahb_br",  AMBA_MONITOR));
    void'(cfg.add_ahb_port("ahb_m01", AMBA_MONITOR));
    void'(cfg.add_apb_port("apb_bus", AMBA_MONITOR));

    // address map, goc nhin cua CPU
    void'(cfg.add_region("ddr",         'h0000_0000, 'h0000_FFFF, "axi_mem", .masters("cpu0,cpu1")));
    // sau bridge AXI->AHB (KasuganoSoraaa): chi transfer word don
    if (bridge_masters != "") begin
      void'(cfg.add_region("cpu_sram",    'h8000_0000, 'h8000_03FF, "ahb_mem", .masters(bridge_masters), .slave_base('h0000), .max_beats(1)));
      // cac vung APB sau bridge AHB->APB: chi truy cap word
      void'(cfg.add_region("cpu_periph0", 'h8000_2000, 'h8000_21FF, "apb_s0",  .masters(bridge_masters), .slave_base('h2000), .access_bytes(4), .max_beats(1)));
      void'(cfg.add_region("cpu_periph1", 'h8000_2200, 'h8000_23FF, "apb_s1",  .masters(bridge_masters), .slave_base('h2200), .access_bytes(4), .max_beats(1)));
    end
    // address map, goc nhin cua DMA (khong co duong toi axi_mem)
    void'(cfg.add_region("dma_sram",    'h0000_0000, 'h0000_03FF, "ahb_mem", .masters("dma")));
    void'(cfg.add_region("dma_periph0", 'h0000_2000, 'h0000_21FF, "apb_s0",  .masters("dma"), .access_bytes(4)));
    void'(cfg.add_region("dma_periph1", 'h0000_2200, 'h0000_23FF, "apb_s1",  .masters("dma"), .access_bytes(4)));
  endfunction

endclass : amba_soc_test

class amba_soc_wait_test extends amba_soc_test;
  `uvm_component_utils(amba_soc_wait_test)

  function new(string name = "amba_soc_wait_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_system();
    cfg.port("axi_mem").axi.slave_cfg[0].max_resp_delay  = 4;
    cfg.port("ahb_mem").ahb.slave_cfg[0].max_resp_delay  = 3;
    cfg.port("apb_s0").apb.slave_cfg[0].max_resp_delay   = 3;
    foreach (cfg.ports[i])
      if (cfg.ports[i].proto == AMBA_AXI && cfg.ports[i].is_master()) begin
        cfg.ports[i].axi.master_cfg[0].bready_backpressure_pct = 30;
        cfg.ports[i].axi.master_cfg[0].rready_backpressure_pct = 30;
      end
  endfunction
endclass : amba_soc_wait_test

class amba_soc_perf_test extends amba_soc_test;
  `uvm_component_utils(amba_soc_perf_test)

  function new(string name = "amba_soc_perf_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_system();
    cfg.num_trans = 200;
    cfg.perf_csv  = 1;
    cfg.port("cpu0").max_beats = 16;
    cfg.port("cpu1").max_beats = 16;
    cfg.port("cpu0").streams   = 4;     // toi da 4 transaction dang bay moi CPU
    cfg.port("cpu1").streams   = 4;
    cfg.port("axi_mem").axi.slave_cfg[0].min_resp_delay = 2;
    cfg.port("axi_mem").axi.slave_cfg[0].max_resp_delay = 8;
    cfg.port("apb_s0").apb.slave_cfg[0].max_resp_delay  = 4;
  endfunction
endclass : amba_soc_perf_test

class amba_soc_fault_test extends amba_soc_test;
  `uvm_component_utils(amba_soc_fault_test)

  function new(string name = "amba_soc_fault_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    string kind = "";
    void'($value$plusargs("SOC_FAULT=%s", kind));
    case (kind)
      // lenh ghi toi axi_mem roi lech 64KB, ra ngoai moi vung cua port:
      // loi dinh tuyen o slave, cac byte khong bao gio toi dung dia chi
      "AWADDR": uvm_config_db#(string)::set(null, "*", "vip_expect", "SYS_ROUTE,SYS_WR_LOST");
      // du lieu doc cua ahb_mem bi sai tren duong qua interconnect
      "HRDATA": uvm_config_db#(string)::set(null, "*", "vip_expect", "SYS_RDATA");
      // loi decoder: apb_s1 cung bi chon moi khi co transfer toi apb_s0; rule ve tin hieu
      // chon va scoreboard deu thay (apb_s1 nhan truy cap ma khong vung nao map toi no)
      "PSEL":   uvm_config_db#(string)::set(null, "*", "vip_expect", "APB_PSEL_ONEHOT,SYS_ROUTE");
      default:  `uvm_fatal("FAULT_TEST", "Run with +SOC_FAULT=AWADDR|HRDATA|PSEL")
    endcase
    super.build_phase(phase);
  endfunction
endclass : amba_soc_fault_test

// cpu0 ghi mot word vao SRAM AHB qua bridge AXI->AHB
class amba_soc_bridge_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_soc_bridge_vseq)
  function new(string name = "amba_soc_bridge_vseq"); super.new(name); endfunction
  virtual task body();
    int unsigned m = cfg.port_idx("cpu0");
    axi_write_pattern(m, 'h0000_0100, 0, 2, AXI_BURST_INCR, 32'h600D_0001);   // crossbar -> axi_mem chay binh thuong
    axi_read(m, 'h0000_0100, 0, 2);
    axi_write_pattern(m, 'h8000_0100, 0, 2, AXI_BURST_INCR, 32'hC0DE_0001);
  endtask
endclass : amba_soc_bridge_vseq

class amba_soc_bridge_test extends amba_soc_test;
  `uvm_component_utils(amba_soc_bridge_test)

  function new(string name = "amba_soc_bridge_test", uvm_component parent = null);
    super.new(name, parent);
    bridge_masters = "cpu0";
  endfunction

  virtual function void build_phase(uvm_phase phase);
    // lenh ghi toi duoc SRAM nhung response B khong bao gio quay ve: rule liveness
    // tren bus AXI, va co lenh ghi o slave ma khong lenh ghi master nao da xong giai thich duoc
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT,SYS_WR_SPURIOUS");
    super.build_phase(phase);
  endfunction

  virtual function void configure_system();
    // rule liveness sau 1000 chu ky tren bus AXI
    foreach (cfg.ports[i])
      if (cfg.ports[i].proto == AMBA_AXI) begin
        if (cfg.ports[i].is_master()) cfg.ports[i].axi.master_cfg[0].resp_timeout = 1000;
        else                          cfg.ports[i].axi.slave_cfg[0].resp_timeout  = 1000;
      end
  endfunction

  // lenh ghi khong co response B: dung sau 20 us
  virtual task run_traffic();
    amba_soc_bridge_vseq v = amba_soc_bridge_vseq::type_id::create("bridge");
    fork
      v.start(env.vsqr);
      #(20us);
    join_any
  endtask
endclass : amba_soc_bridge_test

// Cac lan chay quet cau hinh tren cung SoC: moi lan doi mot yeu to tu
// command line, con lai giong amba_soc_perf_test
//   +SOC_STREAMS=<n>     so transaction dang bay moi CPU (mac dinh 4)
//   +SOC_MEM_DELAY=<d>   do tre response cua axi_mem, random trong [d/4, d] (mac dinh 2..8)
//   +SOC_APB_WAIT=<w>    so wait state cua apb_s0, random trong [0, w] (mac dinh 0..4)
//   +SOC_CPU1_IDLE       cpu1 khong phat traffic, chi mot minh cpu0 dung crossbar
class amba_soc_sweep_test extends amba_soc_perf_test;
  `uvm_component_utils(amba_soc_sweep_test)

  function new(string name = "amba_soc_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_system();
    int unsigned v;
    super.configure_system();
    cfg.perf_csv = 0;
    if ($value$plusargs("SOC_STREAMS=%d", v)) begin
      cfg.port("cpu0").streams = v;
      cfg.port("cpu1").streams = v;
    end
    if ($value$plusargs("SOC_MEM_DELAY=%d", v)) begin
      cfg.port("axi_mem").axi.slave_cfg[0].min_resp_delay = v / 4;
      cfg.port("axi_mem").axi.slave_cfg[0].max_resp_delay = v;
    end
    if ($value$plusargs("SOC_APB_WAIT=%d", v))
      cfg.port("apb_s0").apb.slave_cfg[0].max_resp_delay = v;
    if ($test$plusargs("SOC_CPU1_IDLE")) begin
      cfg.port("cpu1").num_trans    = 0;
      cfg.port("cpu1").unmapped_err = 0;
    end
  endfunction
endclass : amba_soc_sweep_test

`endif // AMBA_SOC_TESTS_SV
