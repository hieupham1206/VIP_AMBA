// Cac test cho chuoi bridge (amba_tb_top).

`ifndef AMBA_SYSTEM_TEST_SV
`define AMBA_SYSTEM_TEST_SV

// Cac pha directed (dia chi cua cong AXI master: m)
class amba_chain_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_chain_vseq)

  int unsigned m;

  function new(string name = "amba_chain_vseq");
    super.new(name);
  endfunction

  virtual task body();
    m = cfg.port_idx("axi_m");

    `uvm_info("AMBA_VSEQ", "Phase 1: single-word writes and read-back", UVM_NONE)
    for (int k = 0; k < 8; k++) begin
      axi_write_pattern(m, 'h1000 + 4 * k, 0, 2, AXI_BURST_INCR, 32'hA5A5_0000 + k);
      axi_read(m, 'h1000 + 4 * k, 0, 2);
    end
  endtask
endclass : amba_chain_vseq

// response loi cua bo nho APB (dia chi ngoai vung)
class amba_chain_resp_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_chain_resp_vseq)
  function new(string name = "amba_chain_resp_vseq"); super.new(name); endfunction
  virtual task body();
    int unsigned m = cfg.port_idx("axi_m");
    axi_write_pattern(m, 'h1000, 0, 2, AXI_BURST_INCR, 32'h600D_600D);
    axi_read(m, 'h1000, 0, 2);
    axi_write_pattern(m, 'h0002_0000, 0, 2, AXI_BURST_INCR, 32'hBAD0_BAD0);
    axi_read(m, 'h0002_0000, 0, 2);
    axi_read(m, 'h1000, 0, 2);
  endtask
endclass : amba_chain_resp_vseq

// mot burst ghi INCR4
class amba_chain_burst_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_chain_burst_vseq)
  function new(string name = "amba_chain_burst_vseq"); super.new(name); endfunction
  virtual task body();
    int unsigned m = cfg.port_idx("axi_m");
    axi_write_pattern(m, 'h1000, 0, 2, AXI_BURST_INCR, 32'h0BAD_F00D);   // beat don chay duoc
    axi_read(m, 'h1000, 0, 2);
    axi_write_pattern(m, 'h1010, 3, 2, AXI_BURST_INCR, 32'hB0B0_0000);
  endtask
endclass : amba_chain_burst_vseq

// ghi mot word, roi ghi lai nua thap cua no voi WSTRB = 0011
class amba_chain_wstrb_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(amba_chain_wstrb_vseq)
  function new(string name = "amba_chain_wstrb_vseq"); super.new(name); endfunction
  virtual task body();
    int unsigned m = cfg.port_idx("axi_m");
    axi_write_pattern(m, 'h1200, 0, 2, AXI_BURST_INCR, 32'h1122_3344);
    axi_write_pattern(m, 'h1200, 0, 2, AXI_BURST_INCR, 32'hDEAD_BEEF, 4'b0011);
    axi_read(m, 'h1200, 0, 2);
  endtask
endclass : amba_chain_wstrb_vseq

// Mo ta he thong cua chuoi bridge
class amba_system_test extends amba_sys_base_test;
  `uvm_component_utils(amba_system_test)

  function new(string name = "amba_system_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    amba_port_cfg m;
    m = cfg.add_axi_port("axi_m",   AMBA_MASTER,  "axi_vif");
    m.unmapped_err = 0;                       // cac bridge chuyen tiep moi dia chi
    void'(cfg.add_ahb_port("ahb_bus", AMBA_MONITOR, "ahb_vif"));
    void'(cfg.add_apb_port("apb_mem", AMBA_SLAVE,   "apb_vif", UVM_PASSIVE));
    void'(cfg.add_region("apb_mem", 'h0000_0000, 'h0000_FFFF, "apb_mem", .access_bytes(4), .max_beats(1)));
    void'(cfg.add_region("apb_oor", 'h0001_0000, 'hFFFF_FFFF, "apb_mem", .check_data(0), .slave_err(1)));
    cfg.num_trans = 20;
  endfunction

  virtual task run_traffic();
    amba_chain_vseq directed = amba_chain_vseq::type_id::create("directed");
    directed.start(env.vsqr);
    `uvm_info("AMBA_VSEQ", "Phase 2: random traffic", UVM_NONE)
    super.run_traffic();
  endtask
endclass : amba_system_test

// Test tiem loi cho cac kiem tra cua AMBA: chay voi +AMBA_FAULT=<kind>.
// Test chi pass khi loi tiem vao duoc dung cac kiem tra mong doi
// phat hien (va khong co gi khac fail).
class amba_fault_test extends amba_system_test;
  `uvm_component_utils(amba_fault_test)

  function new(string name = "amba_fault_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    string kind = "";
    void'($value$plusargs("AMBA_FAULT=%s", kind));
    case (kind)
      // noi dung bo nho bi sai phia sau monitor APB: du lieu doc khac voi
      // du lieu da ghi tren cong APB
      "PSTRB", "PWDATA":
        uvm_config_db#(string)::set(null, "*", "vip_expect", "SYS_SLV_RDATA");
      default:
        `uvm_fatal("FAULT_TEST", "Run with +AMBA_FAULT=PSTRB|PWDATA")
    endcase
    super.build_phase(phase);
  endfunction
endclass : amba_fault_test

// Loi mong doi tren bridge AXI->AHB (KasuganoSoraaa). VIP phai phat hien duoc
// han che nay; test pass khi cac loi da khai bao duoc bao ra.
class amba_bridge_burst_test extends amba_system_test;
  `uvm_component_utils(amba_bridge_burst_test)

  function new(string name = "amba_bridge_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    // burst khong co response B (rule liveness cua AXI checker); cac lenh ghi AHB/APB
    // cua burst da toi bo nho du master chua bao gio xong burst do
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT,SYS_WR_SPURIOUS");
    super.build_phase(phase);
  endfunction

  virtual function void configure_system();
    cfg.port("axi_m").axi.master_cfg[0].resp_timeout = 300;
  endfunction

  virtual task run_traffic();
    amba_chain_burst_vseq v = amba_chain_burst_vseq::type_id::create("burst");
    fork
      v.start(env.vsqr);   // khong tra ve: burst khong co response B
      #(5us);
    join_any
    `uvm_info("AMBA_VSEQ", "INCR4 write burst issued; the test ends without its B response", UVM_NONE)
  endtask
endclass : amba_bridge_burst_test

class amba_bridge_wstrb_test extends amba_system_test;
  `uvm_component_utils(amba_bridge_wstrb_test)

  function new(string name = "amba_bridge_wstrb_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    // WSTRB = 0011: bridge phat lenh ghi AHB ca word, cac byte cao
    // toi bo nho voi gia tri ma khong master nao ghi
    uvm_config_db#(string)::set(null, "*", "vip_expect", "SYS_WR_SPURIOUS");
    super.build_phase(phase);
  endfunction

  virtual task run_traffic();
    amba_chain_wstrb_vseq v = amba_chain_wstrb_vseq::type_id::create("wstrb");
    v.start(env.vsqr);
  endtask
endclass : amba_bridge_wstrb_test

class amba_bridge_resp_test extends amba_system_test;
  `uvm_component_utils(amba_bridge_resp_test)

  function new(string name = "amba_bridge_resp_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    // ma ERROR cua AHB (AMBA 2 HRESP = 01) bi tra ve thanh BRESP / RRESP = 01 = EXOKAY
    uvm_config_db#(string)::set(null, "*", "vip_expect", "BRESP_EXOKAY_MATCH,RRESP_EXOKAY_MATCH,SYS_ERR_LOST");
    super.build_phase(phase);
  endfunction

  virtual task run_traffic();
    amba_chain_resp_vseq v = amba_chain_resp_vseq::type_id::create("resp");
    v.start(env.vsqr);
  endtask
endclass : amba_bridge_resp_test

`endif
