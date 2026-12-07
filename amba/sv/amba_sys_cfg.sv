// Mo ta mot he AMBA: cac port va address map.

`ifndef AMBA_SYS_CFG_SV
`define AMBA_SYS_CFG_SV

typedef enum { AMBA_AXI, AMBA_AHB, AMBA_APB } amba_proto_e;
typedef enum { AMBA_MASTER, AMBA_SLAVE, AMBA_MONITOR } amba_role_e;
typedef bit [63:0] amba_addr_t;

// Mot port cua he
class amba_port_cfg extends uvm_object;
  `uvm_object_utils(amba_port_cfg)

  string                  name;
  int unsigned            idx;            // vi tri trong amba_sys_cfg.ports
  amba_proto_e            proto;
  amba_role_e             role;
  uvm_active_passive_enum is_active;
  string                  vif_name;       // key config_db cua interface

  // cac port master
  bit          unmapped_err = 1;          // interconnect tra loi khi truy cap ngoai cac vung
  amba_addr_t  unmapped_addr = '1;        // dia chi dung cho truy cap ngoai map ('1: tu tim)
  int unsigned max_beats    = 8;          // burst dai nhat ma sequence traffic phat ra
  int          num_trans    = -1;         // so transfer cua sequence traffic (-1: amba_sys_cfg.num_trans)
  int unsigned streams      = 1;          // so luong traffic chay song song (transaction outstanding)

  // moi port: performance monitor cho bus cua no (report hieu nang toan he)
  bit          perf         = 1;

  // Cac port APB slave do cung mot bridge / decoder chon: trong mot nhom chi
  // toi da mot PSELx duoc bat (APB_PSEL_ONEHOT, IHI 0024C 2.1)
  string       apb_group    = "";

  // cau hinh environment theo giao thuc cua port (mot agent)
  axi_env_cfg axi;
  ahb_env_cfg ahb;
  apb_env_cfg apb;

  function new(string name = "amba_port_cfg");
    super.new(name);
  endfunction

  function int unsigned data_bytes();
    case (proto)
      AMBA_AXI: return axi.data_width / 8;
      AMBA_AHB: return ahb.data_width / 8;
      default:  return apb.data_width / 8;
    endcase
  endfunction

  function bit is_master();  return role == AMBA_MASTER;  endfunction
  function bit is_slave();   return role == AMBA_SLAVE;   endfunction

  virtual function string convert2string();
    return $sformatf("%-10s %s %-7s %s vif=%s", name, proto.name(), role.name(),
                     (is_active == UVM_ACTIVE) ? "ACTIVE " : "PASSIVE", vif_name);
  endfunction
endclass : amba_port_cfg

// Mot vung trong address map
class amba_region extends uvm_object;
  `uvm_object_utils(amba_region)

  string       name;
  amba_addr_t  lo, hi;            // goc nhin cua master
  int unsigned port;              // chi so port slave
  amba_addr_t  slave_base;        // dia chi phia slave cua lo
  int          masters[$];        // chi so cac port master duoc phep (rong = tat ca)
  bit          check_data = 1;
  bit          slave_err  = 0;
  int unsigned access_bytes = 0;  // 0: size bat ky; N: chi truy cap N byte co can
  int unsigned max_beats    = 0;  // 0: theo gioi han cua port master; N: burst dai nhat phat o day

  function new(string name = "amba_region");
    super.new(name);
  endfunction

  function bit allows(int unsigned m);
    if (masters.size() == 0) return 1;
    foreach (masters[i]) if (masters[i] == m) return 1;
    return 0;
  endfunction

  function bit contains(amba_addr_t a);           return a >= lo && a <= hi;  endfunction
  function amba_addr_t to_slave(amba_addr_t a);   return a - lo + slave_base; endfunction
  function bit slave_contains(amba_addr_t sa);    return sa >= slave_base && sa <= slave_base + (hi - lo); endfunction
endclass : amba_region

// He thong
class amba_sys_cfg extends uvm_object;
  `uvm_object_utils(amba_sys_cfg)

  amba_port_cfg ports[$];
  amba_region   regions[$];

  // Traffic cua amba_sys_traffic_vseq
  int unsigned num_trans    = 40;   // so transaction moi master
  int unsigned num_unmapped = 2;    // so truy cap ngoai map moi master (port co unmapped_err)

  // Cac component
  bit has_scoreboard = 1;
  int unsigned max_report = 10;     // so dong liet ke cho moi nhom cuoi test

  // Report hieu nang toan he (amba_sys_perf)
  bit          has_perf       = 1;
  int unsigned perf_window    = 1000;   // so chu ky moi cua so bang thong (timeline)
  real         perf_hot_util  = 70.0;   // HOT: muc su dung bus >= nguong nay (%)
  real         perf_hot_stall = 30.0;   // STALL: so chu ky bi ket cua bus >= nguong nay (%)
  bit          perf_csv       = 0;      // ghi file amba_perf_<test>.csv (+AMBA_PERF_CSV)

  function new(string name = "amba_sys_cfg");
    super.new(name);
  endfunction

  // Cac port
  protected function amba_port_cfg new_port(string name, amba_proto_e proto, amba_role_e role,
                                            string vif_name, uvm_active_passive_enum active);
    amba_port_cfg p = amba_port_cfg::type_id::create({name, "_cfg"});
    if (port_idx(name) >= 0) `uvm_fatal("AMBA_SYS_CFG", {"Duplicate port name ", name})
    p.name      = name;
    p.idx       = ports.size();
    p.proto     = proto;
    p.role      = role;
    p.vif_name  = (vif_name == "") ? {name, "_vif"} : vif_name;
    // mac dinh: VIP master va VIP slave memory, monitor thi luon passive
    p.is_active = (role == AMBA_MONITOR) ? UVM_PASSIVE : active;
    ports.push_back(p);
    return p;
  endfunction

  function amba_port_cfg add_axi_port(string name, amba_role_e role, string vif_name = "",
                                      uvm_active_passive_enum active = UVM_ACTIVE,
                                      int unsigned id_width = 4, axi_protocol_e protocol = AXI4);
    amba_port_cfg p = new_port(name, AMBA_AXI, role, vif_name, active);
    p.axi = axi_env_cfg::type_id::create({name, "_axi_cfg"});
    p.axi.protocol         = protocol;
    p.axi.id_width         = id_width;
    p.axi.has_scoreboard   = 0;     // scoreboard cua he kiem tra du lieu
    p.axi.expect_okay_resp = 0;
    if (role == AMBA_MASTER) begin
      p.axi.configure(1, 0);
      p.axi.master_cfg[0].is_active = p.is_active;
      p.axi.master_cfg[0].vif_name  = p.vif_name;
    end else begin
      p.axi.configure(0, 1);
      p.axi.slave_cfg[0].is_active = p.is_active;
      p.axi.slave_cfg[0].vif_name  = p.vif_name;
    end
    if (protocol == AXI4_LITE) p.max_beats = 1;
    return p;
  endfunction

  function amba_port_cfg add_ahb_port(string name, amba_role_e role, string vif_name = "",
                                      uvm_active_passive_enum active = UVM_ACTIVE);
    amba_port_cfg p = new_port(name, AMBA_AHB, role, vif_name, active);
    p.ahb = ahb_env_cfg::type_id::create({name, "_ahb_cfg"});
    p.ahb.has_scoreboard   = 0;
    p.ahb.expect_okay_resp = 0;
    if (role == AMBA_MASTER) begin
      p.ahb.configure(1, 0);
      p.ahb.master_cfg[0].is_active = p.is_active;
      p.ahb.master_cfg[0].vif_name  = p.vif_name;
    end else begin
      p.ahb.configure(0, 1);
      p.ahb.slave_cfg[0].is_active = p.is_active;
      p.ahb.slave_cfg[0].vif_name  = p.vif_name;
    end
    return p;
  endfunction

  function amba_port_cfg add_apb_port(string name, amba_role_e role, string vif_name = "",
                                      uvm_active_passive_enum active = UVM_ACTIVE,
                                      apb_version_e version = APB4);
    amba_port_cfg p = new_port(name, AMBA_APB, role, vif_name, active);
    p.apb = apb_env_cfg::type_id::create({name, "_apb_cfg"});
    p.apb.apb_version      = version;
    p.apb.has_scoreboard   = 0;
    p.apb.expect_okay_resp = 0;
    p.max_beats            = 1;
    if (role == AMBA_MASTER) begin
      p.apb.configure(1, 0);
      p.apb.master_cfg[0].is_active = p.is_active;
      p.apb.master_cfg[0].vif_name  = p.vif_name;
    end else begin
      p.apb.configure(0, 1);
      p.apb.slave_cfg[0].is_active = p.is_active;
      p.apb.slave_cfg[0].vif_name  = p.vif_name;
    end
    return p;
  endfunction

  function int port_idx(string name);
    foreach (ports[i]) if (ports[i].name == name) return i;
    return -1;
  endfunction

  function amba_port_cfg port(string name);
    int i = port_idx(name);
    if (i < 0) `uvm_fatal("AMBA_SYS_CFG", {"Unknown port ", name})
    return ports[i];
  endfunction

  // Address map
  //   masters: ten cac port master cach nhau dau phay ("" = moi master)
  //   slave_base: dia chi phia slave cua lo (mac dinh: lo, khong doi dia chi)
  function amba_region add_region(string name, amba_addr_t lo, amba_addr_t hi, string slave,
                                  string masters = "", bit check_data = 1, bit slave_err = 0,
                                  amba_addr_t slave_base = '1, int unsigned access_bytes = 0,
                                  int unsigned max_beats = 0);
    amba_region r = amba_region::type_id::create(name);
    string cur = "";
    int    s   = port_idx(slave);
    if (s < 0 || ports[s].role != AMBA_SLAVE)
      `uvm_fatal("AMBA_SYS_CFG", $sformatf("Region %s: '%s' is not a slave port", name, slave))
    if (hi < lo) `uvm_fatal("AMBA_SYS_CFG", $sformatf("Region %s: hi < lo", name))
    r.name       = name;
    r.lo         = lo;
    r.hi         = hi;
    r.port       = s;
    r.slave_base = (slave_base == '1) ? lo : slave_base;
    r.check_data = check_data;
    r.slave_err  = slave_err;
    r.access_bytes = access_bytes;
    r.max_beats    = max_beats;
    for (int i = 0; i <= masters.len(); i++) begin
      if (i == masters.len() || masters[i] == "," || masters[i] == " ") begin
        if (cur != "") begin
          int m = port_idx(cur);
          if (m < 0 || ports[m].role != AMBA_MASTER)
            `uvm_fatal("AMBA_SYS_CFG", $sformatf("Region %s: '%s' is not a master port", name, cur))
          r.masters.push_back(m);
        end
        cur = "";
      end else cur = {cur, masters[i]};
    end
    regions.push_back(r);
    return r;
  endfunction

  // Vung ma master m truy cap toi tai dia chi a (null: m khong co map o do)
  function amba_region route(int unsigned m, amba_addr_t a);
    foreach (regions[i]) if (regions[i].allows(m) && regions[i].contains(a)) return regions[i];
    return null;
  endfunction

  // Vung cua port slave p chua dia chi slave sa (null: khong master nao toi duoc)
  function amba_region reverse(int unsigned p, amba_addr_t sa);
    foreach (regions[i]) if (regions[i].port == p && regions[i].slave_contains(sa)) return regions[i];
    return null;
  endfunction

  function void get_masters(ref int unsigned q[$]);
    q.delete();
    foreach (ports[i]) if (ports[i].role == AMBA_MASTER) q.push_back(i);
  endfunction

  // Mot dia chi khong vung nao cap cho master m (de thu decode error); 0 neu khong tim duoc
  function bit find_unmapped(int unsigned m, output amba_addr_t a);
    amba_addr_t cand[$];
    if (ports[m].unmapped_addr != '1) begin a = ports[m].unmapped_addr; return 1; end
    cand.push_back(0);
    foreach (regions[i]) begin
      cand.push_back(((regions[i].hi >> 12) + 1) << 12);   // trang 4KB tiep theo sau mot vung
      if (regions[i].lo >= 'h1000) cand.push_back(((regions[i].lo >> 12) - 1) << 12);
    end
    cand.push_back(64'h4000_0000);
    cand.push_back(64'hC000_0000);
    foreach (cand[i]) begin
      bit hit = 0;
      if (cand[i] > 64'hFFFF_F000) continue;      // bus 32 bit
      foreach (regions[j]) if (regions[j].allows(m) &&
                               !(regions[j].hi < cand[i] || regions[j].lo > cand[i] + 'hFFF)) hit = 1;
      if (!hit) begin a = cand[i]; return 1; end
    end
    return 0;
  endfunction

  virtual function string convert2string();
    string s = "AMBA system\n  ports:\n";
    foreach (ports[i]) s = {s, $sformatf("    [%0d] %s\n", i, ports[i].convert2string())};
    s = {s, "  address map:\n"};
    foreach (regions[i]) begin
      string ms = "";
      amba_region r = regions[i];
      foreach (r.masters[k]) ms = {ms, (k ? "," : ""), ports[r.masters[k]].name};
      s = {s, $sformatf("    %-12s 0x%08h-0x%08h -> %-8s @0x%08h  masters=%s%s%s%s%s\n", r.name, r.lo, r.hi,
                        ports[r.port].name, r.slave_base, (ms == "") ? "all" : ms,
                        r.check_data ? "" : " no-data-check", r.slave_err ? " slave-error" : "",
                        r.access_bytes ? $sformatf(" %0d-byte accesses", r.access_bytes) : "",
                        r.max_beats ? $sformatf(" max %0d beats", r.max_beats) : "")};
    end
    return s;
  endfunction
endclass : amba_sys_cfg

`endif // AMBA_SYS_CFG_SV
