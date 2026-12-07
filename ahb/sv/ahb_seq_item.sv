// Sequence item AHB (mot transfer).
`ifndef AHB_SEQ_ITEM_SV
`define AHB_SEQ_ITEM_SV

class ahb_seq_item extends uvm_sequence_item;

  // Thuoc tinh address/control co ban
  rand bit [AHB_MAX_ADDR_WIDTH-1:0] addr;
  rand ahb_trans_e                  trans;
  rand ahb_direction_e              direction;
  rand ahb_size_e                   size;
  rand ahb_burst_e                  burst;
  rand bit [3:0]                    prot;
  rand bit                          lock;       // HMASTLOCK: thuoc chuoi locked

  // Thuoc tinh du lieu
  rand bit [AHB_MAX_DATA_WIDTH-1:0] wdata;
  logic [AHB_MAX_DATA_WIDTH-1:0]    rdata;      // 4 trang thai: scoreboard thay duoc X
  
  // Response (driver/monitor dien vao; sequence cua slave gan resp va
  // resp_delay de chon cach tra loi cua slave active)
  rand ahb_resp_e                   resp;
  rand int unsigned                 resp_delay; // so wait state cua slave (HREADYOUT thap); monitor do
  bit                               aborted;    // bi cat ngang do reset bus

  // Timing cua master
  rand int unsigned                 delay;      // so chu ky IDLE truoc transfer nay (monitor do)
  rand int unsigned                 busy_cycles;// beat SEQ: so chu ky BUSY truoc no (monitor do)

  // Tiem loi giao thuc (thuong gan tu callback ahb_master_driver_cb)
  ahb_inject_e                      inject = AHB_INJ_NONE;

  // Yeu cau driver tra response item (put_response) khi data phase ket thuc.
  // Driver pipeline nha item luc address duoc nhan, nen ai can HRDATA/HRESP
  // cua item minh (vi du register adapter) thi bat bit nay.
  bit                               want_response = 0;

  // copy / compare / print viet tay (do_copy, do_compare, do_print)
  // thay cho macro uvm_field_*
  `uvm_object_utils(ahb_seq_item)

  // Constraints
  constraint c_default_delays {
    soft delay == 0;
    soft resp == AHB_OKAY;
    soft resp_delay == 0;
    resp_delay < 50;  // Phong vong lap vo han
    soft busy_cycles == 0;
    soft lock == 0;
    busy_cycles <= 8;
    (trans != AHB_SEQ) -> busy_cycles == 0;  // BUSY chi o trong burst, truoc mot beat SEQ
  }

  constraint c_default_trans {
    // Mac dinh sinh NONSEQ hoac SEQ. IDLE va BUSY xu ly rieng.
    soft trans inside {AHB_NONSEQ, AHB_SEQ};
    // Kich thuoc mac dinh 32 bit (size=2)
    soft size == AHB_SIZE_32;
    // Mac dinh burst SINGLE
    soft burst == AHB_SINGLE;
  }

  constraint c_aligned_addr {
    // Dia chi phai can theo size
    (addr & ((32'h1 << size) - 1)) == 0;
  }

  function new(string name = "ahb_seq_item");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    ahb_seq_item r;
    if (!$cast(r, rhs)) `uvm_fatal("AHB_SEQ_ITEM", "Cast failed in do_copy")
    super.do_copy(rhs);
    addr = r.addr;  trans = r.trans;  direction = r.direction;  size = r.size;
    burst = r.burst;  prot = r.prot;  lock = r.lock;
    wdata = r.wdata;  rdata = r.rdata;  resp = r.resp;  resp_delay = r.resp_delay;
    aborted = r.aborted;  delay = r.delay;  busy_cycles = r.busy_cycles;
    inject = r.inject;  want_response = r.want_response;
  endfunction

  // cac truong request va ket qua transfer
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    ahb_seq_item r;
    if (!$cast(r, rhs)) return 0;
    return super.do_compare(rhs, comparer) &&
           addr == r.addr && trans == r.trans && direction == r.direction &&
           size == r.size && burst == r.burst && prot == r.prot && lock == r.lock &&
           wdata == r.wdata && rdata === r.rdata && resp == r.resp;
  endfunction

  virtual function void do_print(uvm_printer printer);
    super.do_print(printer);
    printer.print_string("trans",       trans.name());
    printer.print_string("direction",   direction.name());
    printer.print_string("addr",        $sformatf("0x%0h", addr));
    printer.print_string("size",        size.name());
    printer.print_string("burst",       burst.name());
    printer.print_string("prot",        $sformatf("0x%0h", prot));
    printer.print_string("lock",        $sformatf("%0d", lock));
    printer.print_string("wdata",       $sformatf("0x%0h", wdata));
    printer.print_string("rdata",       $sformatf("0x%0h", rdata));
    printer.print_string("resp",        resp.name());
    printer.print_string("resp_delay",  $sformatf("%0d", resp_delay));
    printer.print_string("delay",       $sformatf("%0d", delay));
    printer.print_string("busy_cycles", $sformatf("%0d", busy_cycles));
    printer.print_string("aborted",     $sformatf("%0d", aborted));
    printer.print_string("inject",      inject.name());
  endfunction

  virtual function string convert2string();
    return $sformatf("AHB %s %s addr=0x%0h size=%s burst=%s lock=%0d %s=0x%0h resp=%s",
                     trans.name(), direction.name(), addr, size.name(), burst.name(), lock,
                     direction == AHB_WRITE ? "wdata" : "rdata",
                     direction == AHB_WRITE ? wdata : rdata, resp.name());
  endfunction

endclass : ahb_seq_item

`endif // AHB_SEQ_ITEM_SV
