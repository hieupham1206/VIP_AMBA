`ifndef AXI_MASTER_BASE_SEQ_SV
`define AXI_MASTER_BASE_SEQ_SV

class axi_master_base_seq extends axi_base_seq;
  `uvm_object_utils(axi_master_base_seq)

  function new(string name = "axi_master_base_seq");
    super.new(name);
  endfunction

endclass : axi_master_base_seq

// Mot transaction ghi (AW, cac beat W, B).
//   addr, id, len, size, burst      AWADDR, AWID, AWLEN, AWSIZE, AWBURST
//   lock, cache, prot, qos, region  thuoc tinh (mac dinh: truy cap thuong, 0)
//   data[i]        WDATA cua beat i (gia tri tren bus: beat narrow nam tren lane cua no)
//   strb[i]        WSTRB cua beat i; 0 (mac dinh): cac lane dang dung cua beat,
//                  neu khac 0 thi AND voi cac lane do (A3.4.3)
//   delay          so chu ky truoc address phase
//   chk_resp       1: bao loi neu BRESP khac exp_resp
//   resp           BRESP (output)
// Cac rule hop le (4KB, do dai va can cua WRAP, do dai FIXED) la hard constraint
class axi_master_write_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_master_write_seq)

  rand bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [AXI_MAX_ID_WIDTH-1:0]   id;
  rand bit [7:0]                    len;
  rand bit [2:0]                    size;
  rand axi_burst_e                  burst;
  rand axi_lock_e                   lock;
  rand bit [3:0]                    cache;
  rand bit [2:0]                    prot;
  rand bit [3:0]                    qos;
  rand bit [3:0]                    region;
  rand logic [AXI_MAX_DATA_WIDTH-1:0] data[$];
  rand bit [AXI_MAX_STRB_WIDTH-1:0] strb[$];
  rand int                          delay;
  rand bit                          chk_resp;
  rand axi_resp_e                   exp_resp;
  int unsigned                      data_bytes = `AXI_IF_DATA_WIDTH / 8;   // lay tu agent

  axi_resp_e                        resp;

  constraint c_legal {
    soft burst == AXI_BURST_INCR;
    burst != AXI_BURST_RSVD;
    soft len == 0;
    soft size == ((data_bytes >= 4) ? 2 : $clog2(data_bytes));
    (1 << size) <= data_bytes;
    (burst == AXI_BURST_FIXED) -> (len <= 15);
    (burst == AXI_BURST_WRAP)  -> (len inside {1, 3, 7, 15} && (addr % (1 << size)) == 0);
    (burst == AXI_BURST_INCR)  -> ((addr & 'hFFF) + ((len + 1) << size) <= 4096);   // A3.4.1
    data.size() == len + 1;
    strb.size() == len + 1;
    foreach (strb[i]) soft strb[i] == 0;
    soft lock == AXI_LOCK_NORMAL;  soft cache == 0;  soft prot == 0;  soft qos == 0;  soft region == 0;
    delay inside {[0:10]};
    soft chk_resp == 0;
    soft exp_resp == AXI_RESP_OKAY;
  }

  function new(string name = "axi_master_write_seq");
    super.new(name);
    size  = 2;
    burst = AXI_BURST_INCR;
    data.push_back('0);
    strb.push_back('0);
  endfunction

  function void pre_randomize();
    if (get_cfg() != null) data_bytes = bus_bytes();
  endfunction

  virtual task body();
    req = new_item("write_item");
    start_item(req);
    if (!req.randomize() with {
          direction == AXI_WRITE;
          addr == local::addr;  id == local::id;  len == local::len;  size == local::size;  burst == local::burst;
          lock == local::lock;  cache == local::cache;  prot == local::prot;  qos == local::qos;  region == local::region;
          delay == local::delay;
          data.size() == local::len + 1;  foreach (data[i]) data[i] == local::data[i];
          strb.size() == local::len + 1;  foreach (strb[i]) strb[i] == local::strb[i];
        })
      `uvm_error(get_type_name(), "Randomization failed")
    finish_item(req);
    get_response(rsp);
    resp = (rsp.resp.size() > 0) ? rsp.resp[0] : AXI_RESP_OKAY;
    if (chk_resp && resp != exp_resp)
      `uvm_error(get_type_name(), $sformatf("Write 0x%08h: BRESP %s, expected %s", addr, resp.name(), exp_resp.name()))
  endtask
endclass : axi_master_write_seq

// Mot transaction doc (AR, cac beat R).
//   addr, id, len, size, burst, thuoc tinh, delay   giong axi_master_write_seq
//   chk_data       1: so cac lane dang dung cua moi beat voi exp_data[i]
//   chk_resp       1: bao loi neu co RRESP khac exp_resp
//   data[i], resp[i]   du lieu doc (gia tri tren bus, 4 trang thai) va RRESP cua beat i (output)
class axi_master_read_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_master_read_seq)

  rand bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [AXI_MAX_ID_WIDTH-1:0]   id;
  rand bit [7:0]                    len;
  rand bit [2:0]                    size;
  rand axi_burst_e                  burst;
  rand axi_lock_e                   lock;
  rand bit [3:0]                    cache;
  rand bit [2:0]                    prot;
  rand bit [3:0]                    qos;
  rand bit [3:0]                    region;
  rand int                          delay;
  rand bit                          chk_data;
  rand logic [AXI_MAX_DATA_WIDTH-1:0] exp_data[$];
  rand bit                          chk_resp;
  rand axi_resp_e                   exp_resp;
  int unsigned                      data_bytes = `AXI_IF_DATA_WIDTH / 8;

  logic [AXI_MAX_DATA_WIDTH-1:0]    data[$];
  axi_resp_e                        resp[$];

  constraint c_legal {
    soft burst == AXI_BURST_INCR;
    burst != AXI_BURST_RSVD;
    soft len == 0;
    soft size == ((data_bytes >= 4) ? 2 : $clog2(data_bytes));
    (1 << size) <= data_bytes;
    (burst == AXI_BURST_FIXED) -> (len <= 15);
    (burst == AXI_BURST_WRAP)  -> (len inside {1, 3, 7, 15} && (addr % (1 << size)) == 0);
    (burst == AXI_BURST_INCR)  -> ((addr & 'hFFF) + ((len + 1) << size) <= 4096);
    soft lock == AXI_LOCK_NORMAL;  soft cache == 0;  soft prot == 0;  soft qos == 0;  soft region == 0;
    delay inside {[0:10]};
    soft chk_data == 0;
    exp_data.size() == (chk_data ? len + 1 : 0);
    soft chk_resp == 0;
    soft exp_resp == AXI_RESP_OKAY;
  }

  function new(string name = "axi_master_read_seq");
    super.new(name);
    size  = 2;
    burst = AXI_BURST_INCR;
  endfunction

  function void pre_randomize();
    if (get_cfg() != null) data_bytes = bus_bytes();
  endfunction

  virtual task body();
    req = new_item("read_item");
    start_item(req);
    if (!req.randomize() with {
          direction == AXI_READ;
          addr == local::addr;  id == local::id;  len == local::len;  size == local::size;  burst == local::burst;
          lock == local::lock;  cache == local::cache;  prot == local::prot;  qos == local::qos;  region == local::region;
          delay == local::delay;
        })
      `uvm_error(get_type_name(), "Randomization failed")
    finish_item(req);
    get_response(rsp);
    data = rsp.data;
    resp = rsp.resp;
    if (chk_data) begin
      axi_seq_item lanes = new_item("lanes");     // cac byte lane dang dung cua moi beat
      lanes.addr = addr;  lanes.len = len;  lanes.size = size;  lanes.burst = burst;
      lanes.compute_wstrb();
      foreach (exp_data[i])
        for (int b = 0; b < data_bytes; b++)
          if (lanes.strb[i][b] && (i >= data.size() || data[i][b*8 +: 8] !== exp_data[i][b*8 +: 8])) begin
            `uvm_error(get_type_name(), $sformatf("Read 0x%08h beat %0d: data 0x%0h, expected 0x%0h",
                       addr, i, (i < data.size()) ? data[i] : 'x, exp_data[i]))
            break;
          end
    end
    if (chk_resp) foreach (resp[i])
      if (resp[i] != exp_resp) begin
        `uvm_error(get_type_name(), $sformatf("Read 0x%08h beat %0d: RRESP %s, expected %s", addr, i, resp[i].name(), exp_resp.name()))
        break;
      end
  endtask
endclass : axi_master_read_seq

// Ghi mot burst, roi doc lai va so cac lane da ghi
// (tu kiem tra, khong can scoreboard)
class axi_master_write_read_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_master_write_read_seq)

  rand bit [AXI_MAX_ADDR_WIDTH-1:0] addr;
  rand bit [AXI_MAX_ID_WIDTH-1:0]   id;
  rand bit [7:0]                    len;
  rand bit [2:0]                    size;
  rand axi_burst_e                  burst;
  rand logic [AXI_MAX_DATA_WIDTH-1:0] data[$];

  constraint c_defaults {
    soft burst == AXI_BURST_INCR;  soft len == 0;  soft size == 2;  soft id == 0;
    data.size() == len + 1;
  }

  function new(string name = "axi_master_write_read_seq");
    super.new(name);
    size  = 2;
    burst = AXI_BURST_INCR;
    data.push_back('0);
  endfunction

  virtual task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    `uvm_do_with(wr, { addr == local::addr; id == local::id; len == local::len; size == local::size; burst == local::burst;
                       foreach (data[i]) data[i] == local::data[i]; delay == 0; })
    // Burst FIXED: moi beat dung cung dia chi, nen beat doc nao cung
    // tra ve du lieu cua beat ghi cuoi cung (A3.4.1)
    `uvm_do_with(rd, { addr == local::addr; id == local::id; len == local::len; size == local::size; burst == local::burst;
                       chk_data == 1; delay == 0;
                       foreach (exp_data[i]) exp_data[i] == ((local::burst == AXI_BURST_FIXED) ? local::data[local::len] : local::data[i]); })
  endtask
endclass : axi_master_write_read_seq

// Sanity: ghi va doc lai mot word don va mot burst INCR4 (tu kiem tra)
class axi_master_sanity_seq extends axi_master_base_seq;
  `uvm_object_utils(axi_master_sanity_seq)

  function new(string name = "axi_master_sanity_seq");
    super.new(name);
  endfunction

  task body();
    axi_master_write_read_seq wr_rd;
    `uvm_do_with(wr_rd, { addr == 32'h0000_1000; len == 0; data[0] == 32'hDEADBEEF; })
    `uvm_do_with(wr_rd, { addr == 32'h0000_2000; len == 3;
                          data[0] == 32'h11112222; data[1] == 32'h33334444;
                          data[2] == 32'h55556666; data[3] == 32'h77778888; })
    `uvm_info("SANITY", "Single and burst write/read-back done", UVM_NONE)
  endtask
endclass : axi_master_sanity_seq

`endif
