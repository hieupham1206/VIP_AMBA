// Goc nhin theo byte cua traffic tren mot port, va adapter cho ba giao thuc.

`ifndef AMBA_SYS_ADAPTERS_SV
`define AMBA_SYS_ADAPTERS_SV

typedef class amba_sys_scoreboard;

class amba_sys_txn extends uvm_object;
  `uvm_object_utils(amba_sys_txn)

  int unsigned port;
  bit          write;
  amba_addr_t  addr[$];
  logic [7:0]  data[$];
  bit          err[$];
  string       desc;

  function new(string name = "amba_sys_txn");
    super.new(name);
  endfunction

  function void add(amba_addr_t a, logic [7:0] d, bit e);
    addr.push_back(a);  data.push_back(d);  err.push_back(e);
  endfunction
endclass : amba_sys_txn

// AXI
class amba_axi_adapter extends uvm_subscriber #(axi_seq_item);
  `uvm_component_utils(amba_axi_adapter)

  amba_sys_scoreboard sb;
  int unsigned        port;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Cac byte lane dang dung cua beat i (A3.4.2): tu dia chi cua beat toi het
  // container AxSIZE cua no
  static function bit [AXI_MAX_STRB_WIDTH-1:0] beat_lanes(axi_seq_item t, int i, int unsigned bus_bytes);
    amba_addr_t ba   = t.get_beat_addr(i);
    amba_addr_t base = (ba / bus_bytes) * bus_bytes;
    int unsigned nb  = 1 << t.size;
    int lo = ba - base;
    int hi = ((ba / nb) * nb - base) + nb - 1;
    bit [AXI_MAX_STRB_WIDTH-1:0] l = '0;
    if (hi >= bus_bytes) hi = bus_bytes - 1;
    for (int k = lo; k <= hi; k++) l[k] = 1'b1;
    return l;
  endfunction

  function void write(axi_seq_item t);
    amba_sys_txn tx;
    int unsigned bus_bytes = (t.data_width > 0) ? t.data_width / 8 : 4;
    bit wr = (t.direction == AXI_WRITE);
    if (t.aborted) return;
    tx = amba_sys_txn::type_id::create("axi_txn");
    tx.port  = port;
    tx.write = wr;
    tx.desc  = t.convert2string();
    foreach (t.data[i]) begin
      amba_addr_t base = (amba_addr_t'(t.get_beat_addr(i)) / bus_bytes) * bus_bytes;
      bit [AXI_MAX_STRB_WIDTH-1:0] lanes;
      bit e;
      if (wr) begin
        if (i >= t.strb.size()) break;
        lanes = t.strb[i];
        e = (t.resp.size() > 0) && (t.resp[0] inside {AXI_RESP_SLVERR, AXI_RESP_DECERR});
      end else begin
        lanes = beat_lanes(t, i, bus_bytes);
        e = (i < t.resp.size()) && (t.resp[i] inside {AXI_RESP_SLVERR, AXI_RESP_DECERR});
      end
      for (int k = 0; k < bus_bytes; k++)
        if (lanes[k]) tx.add(base + k, t.data[i][k*8 +: 8], e);
    end
    sb.observe(tx);
  endfunction
endclass : amba_axi_adapter

// AHB (moi beat mot item)
class amba_ahb_adapter extends uvm_subscriber #(ahb_seq_item);
  `uvm_component_utils(amba_ahb_adapter)

  amba_sys_scoreboard sb;
  int unsigned        port;
  int unsigned        bus_bytes = 4;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void write(ahb_seq_item t);
    amba_sys_txn tx;
    int unsigned nb   = 1 << t.size;
    amba_addr_t  a0   = (t.addr / nb) * nb;
    int unsigned lane = a0 % bus_bytes;
    if (t.aborted) return;
    tx = amba_sys_txn::type_id::create("ahb_txn");
    tx.port  = port;
    tx.write = (t.direction == AHB_WRITE);
    tx.desc  = t.convert2string();
    for (int k = 0; k < nb && lane + k < bus_bytes; k++)
      tx.add(a0 + k, tx.write ? t.wdata[(lane + k)*8 +: 8] : t.rdata[(lane + k)*8 +: 8], t.resp == AHB_ERROR);
    sb.observe(tx);
  endfunction
endclass : amba_ahb_adapter

// APB
class amba_apb_adapter extends uvm_subscriber #(apb_seq_item);
  `uvm_component_utils(amba_apb_adapter)

  amba_sys_scoreboard sb;
  int unsigned        port;
  int unsigned        bus_bytes = 4;
  bit                 apb3      = 0;   // khong co PSTRB: lenh ghi cap nhat moi lane

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void write(apb_seq_item t);
    amba_sys_txn tx;
    amba_addr_t  base = (t.addr / bus_bytes) * bus_bytes;
    if (t.aborted) return;
    tx = amba_sys_txn::type_id::create("apb_txn");
    tx.port  = port;
    tx.write = (t.direction == APB_WRITE);
    tx.desc  = t.convert2string();
    for (int k = 0; k < bus_bytes; k++)
      if (!tx.write)        tx.add(base + k, t.rdata[k*8 +: 8], t.resp == APB_SLVERR);
      else if (apb3 || t.strb[k]) tx.add(base + k, t.data[k*8 +: 8], t.resp == APB_SLVERR);
    sb.observe(tx);
  endfunction
endclass : amba_apb_adapter

`endif // AMBA_SYS_ADAPTERS_SV
