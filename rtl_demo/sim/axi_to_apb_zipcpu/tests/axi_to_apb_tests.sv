// Cac test cho bridge axil2apb cua ZipCPU.

`ifndef AXI_TO_APB_TESTS_SV
`define AXI_TO_APB_TESTS_SV

`include "axi_base_test.sv"

class axi_to_apb_base_test extends axi_base_test;
  `uvm_component_utils(axi_to_apb_base_test)

  bit [31:0] regs[4] = '{32'h04, 32'h08, 32'h10, 32'h14};   // GPIO DIR, OUT, TR_TYPE, TR_LVL0

  function new(string name = "axi_to_apb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // SVA cua bus APB giua bridge va GPIO van bat trong cac test nay,
  // tru PSTRB_READ_ZERO (loi cua bridge, axi_to_apb_pstrb_read_test)
  virtual function void connect_phase(uvm_phase phase);
    virtual apb_if v;
    super.connect_phase(phase);
    if (uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", v)) v.sva_pstrb_read_zero = 0;
  endfunction
endclass

// Ghi va doc lai bon thanh ghi GPIO qua bridge
class axi_to_apb_basic_test extends axi_to_apb_base_test;
  `uvm_component_utils(axi_to_apb_basic_test)
  function new(string name = "axi_to_apb_basic_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] data[4] = '{32'hFFFF_FFFF, 32'h1234_5678, 32'hCAFE_BABE, 32'hDEAD_BEEF};
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    foreach (regs[i]) begin
      write_reg(regs[i], data[i]);
      read_reg(regs[i], d);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_apb_basic_test

// Cac cap ghi / doc lien tiep voi pattern xen ke
class axi_to_apb_stress_test extends axi_to_apb_base_test;
  `uvm_component_utils(axi_to_apb_stress_test)
  function new(string name = "axi_to_apb_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit [31:0] data[4] = '{32'h5555_5555, 32'hAAAA_AAAA, 32'h3333_3333, 32'hCCCC_CCCC};
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    foreach (regs[i]) begin
      write_reg(regs[i], data[i]);
      read_reg(regs[i], d);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_apb_stress_test

// 10 cap ghi / doc ngau nhien tren bon thanh ghi
class axi_to_apb_random_test extends axi_to_apb_base_test;
  `uvm_component_utils(axi_to_apb_random_test)
  function new(string name = "axi_to_apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    for (int i = 0; i < 10; i++) begin
      bit [31:0] a = regs[$urandom_range(0, 3)];
      write_reg(a, $urandom());
      read_reg(a, d);
    end
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_apb_random_test

// Bon thread, moi thread mot thanh ghi, cung luc phat cac cap ghi / doc
// de kenh ghi va kenh doc tranh nhau phia APB va request moi toi
// trong luc bridge dang ban; BREADY / RREADY giu thap mot nua
// so chu ky (back-pressure tren response, A3.2.1). Mot lenh ghi don di
// truoc: bo phan xu doc / ghi cua bridge (write_grant) chua co gia tri
// reset cho toi transfer dau tien (xem axi_to_apb_first_rw_test)
class axi_to_apb_pipelined_test extends axi_to_apb_base_test;
  `uvm_component_utils(axi_to_apb_pipelined_test)
  function new(string name = "axi_to_apb_pipelined_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_env();
    super.configure_env();
    env_cfg.master_cfg[0].bready_backpressure_pct = 50;
    env_cfg.master_cfg[0].rready_backpressure_pct = 50;
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #50ns;
    write_reg(regs[0], 32'h0);
    foreach (regs[t]) begin
      automatic int k = t;
      fork
        for (int i = 0; i < 40; i++) begin
          logic [31:0] d;
          if ($urandom_range(1)) write_reg(regs[k], $urandom());
          else                   read_reg(regs[k], d);
        end
      join_none
    end
    wait fork;
    #100ns;
    phase.drop_objection(this);
  endtask
endclass : axi_to_apb_pipelined_test

// Test bat loi: lenh ghi dau tien va lenh doc dau tien sau reset toi
// cung mot chu ky. write_grant, thanh ghi chuyen qua lai giua doc va ghi
// cua bridge, khong co reset cung khong co gia tri khoi tao, nen no
// la X cho toi transfer dau tien; khi ca hai request dang cho, khong nhanh
// "if" nao chan mot ben duoc chay, axil_read_ready va axil_write_ready
// deu bang 1, lenh doc di sang APB con skid buffer cua lenh ghi nha lenh ghi
// ra nhu the da gui. Lenh ghi khong bao gio toi APB va khong co response
// B (B_RESP_TIMEOUT cua protocol checker)
class axi_to_apb_first_rw_test extends axi_to_apb_base_test;
  `uvm_component_utils(axi_to_apb_first_rw_test)
  function new(string name = "axi_to_apb_first_rw_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "B_RESP_TIMEOUT");
    super.build_phase(phase);
  endfunction

  virtual task run_phase(uvm_phase phase);
    logic [31:0] d;
    phase.raise_objection(this);
    #50ns;
    fork
      write_reg(regs[3], 32'h0000_00A5);   // khong bao gio duoc tra loi
      read_reg(regs[2], d);
    join_none
    #60us;
    disable fork;
    phase.drop_objection(this);
  endtask
endclass : axi_to_apb_first_rw_test

// Bridge nhin tu ca hai cong: master AXI4-Lite va mot cong APB passive
// co protocol checker va SVA. Scoreboard cua he map moi byte cua master
// qua address map sang (cong APB, PADDR) va kiem tra cung cac byte do
// xuat hien phia APB, nen kiem tra duoc doi dia chi, transfer bi mat
// hoac bi thua va du lieu tren bus APB, khong chi du lieu doc lai qua
// bridge. GPIO nam o 0x4000_0000 giong address map cua SoC, nen cac bit
// dia chi cao phai di qua bridge. GPIO khong phai bo nho (thanh ghi input
// cua no theo chan): du lieu duoc ghep giua hai cong, khong so voi mo hinh
// bo nho, va traffic la mot luong ghi va mot luong doc tren thanh ghi ngau
// nhien tranh nhau bridge (traffic mac dinh chi nham vao vung bo nho). Mot
// lenh ghi don di truoc (write_grant khong co gia tri reset, xem axi_to_apb_first_rw_test)
class axi_to_apb_sys_vseq extends amba_sys_base_vseq;
  `uvm_object_utils(axi_to_apb_sys_vseq)
  int unsigned n = 100;   // so transfer moi luong
  function new(string name = "axi_to_apb_sys_vseq");
    super.new(name);
  endfunction
  virtual task body();
    int unsigned m = cfg.port_idx("axi_m");
    axi_write_pattern(m, 'h4000_0004, 0, 2, AXI_BURST_INCR, 32'h0);
    fork
      repeat (n) axi_write(m, 'h4000_0000 + 4 * $urandom_range(0, 15));
      repeat (n) axi_read(m, 'h4000_0000 + 4 * $urandom_range(0, 15));
    join
  endtask
endclass : axi_to_apb_sys_vseq

class axi_to_apb_sys_test extends amba_sys_base_test;
  `uvm_component_utils(axi_to_apb_sys_test)
  function new(string name = "axi_to_apb_sys_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    amba_port_cfg m;
    m = cfg.add_axi_port("axi_m", AMBA_MASTER, "axi_vif", .protocol(AXI4_LITE));
    m.unmapped_err = 0;                       // bridge chuyen tiep moi dia chi
    void'(cfg.add_apb_port("gpio", AMBA_SLAVE, "apb_vif", UVM_PASSIVE));
    void'(cfg.add_region("gpio", 'h4000_0000, 'h4000_003F, "gpio", .check_data(0), .access_bytes(4)));
  endfunction

  // Bridge giu PSTRB cua lenh ghi truoc trong luc doc (PSTRB_READ_ZERO,
  // axi_to_apb_pstrb_read_test): chi rule do bi tat trong test nay
  virtual function void configure_system();
    cfg.port("gpio").apb.slave_cfg[0].chk_pstrb_read_zero = 0;
  endfunction

  virtual task run_traffic();
    axi_to_apb_sys_vseq vseq = axi_to_apb_sys_vseq::type_id::create("vseq");
    vseq.start(env.vsqr);
  endtask
endclass : axi_to_apb_sys_test

// Test bat loi: trong luc doc bridge lai PSTRB bang strobe cua lenh
// ghi truoc (M_APB_PWSTRB chi duoc nap tu skid buffer du lieu
// ghi). IHI 0024C 3.2: PSTRB phai THAP khi doc. Chi
// thay duoc o phia APB cua bridge
class axi_to_apb_pstrb_read_test extends axi_to_apb_sys_test;
  `uvm_component_utils(axi_to_apb_pstrb_read_test)
  function new(string name = "axi_to_apb_pstrb_read_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    uvm_config_db#(string)::set(null, "*", "vip_expect", "PSTRB_READ_ZERO");
    super.build_phase(phase);
  endfunction

  virtual function void configure_system();
  endfunction
endclass : axi_to_apb_pstrb_read_test

`endif
