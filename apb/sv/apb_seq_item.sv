// Sequence item APB (mot transfer).

`ifndef APB_SEQ_ITEM_SV
`define APB_SEQ_ITEM_SV

class apb_seq_item extends uvm_sequence_item;

  // Cac truong cua transaction
  rand bit [APB_MAX_ADDR_WIDTH-1:0]  addr;
  rand bit [APB_MAX_DATA_WIDTH-1:0]  data;
  rand apb_direction_e               direction;
  rand bit [APB_MAX_STRB_WIDTH-1:0]  strb;
  rand bit [2:0]                     prot;
  rand int unsigned                  delay;         // master: so chu ky idle truoc transfer nay

  // Cac truong response (driver/monitor dien vao; sequence cua slave gan de
  // chon cach tra loi cua slave active)
  logic [APB_MAX_DATA_WIDTH-1:0]     rdata;         // du lieu doc tra ve (4 trang thai: scoreboard thay duoc X)
  rand apb_resp_e                    resp;          // response APB (okay/slverr)
  rand int unsigned                  resp_delay;    // slave: so wait state PREADY
  bit                                aborted;       // bi cat ngang do reset bus

  // Tiem loi giao thuc (thuong gan tu callback apb_master_driver_cb)
  apb_inject_e                       inject = APB_INJ_NONE;

  // Cau hinh (sequence/config gan)
  int unsigned addr_width = 32;
  int unsigned data_width = 32;

  // copy / compare / print viet tay (do_copy, do_compare, do_print)
  // thay cho macro uvm_field_*
  `uvm_object_utils(apb_seq_item)

  // Constraints

  // Can dia chi theo do rong du lieu
  constraint c_addr_align {
    if (data_width == 8) {
      // bus 8 bit: dia chi nao cung la can
    } else if (data_width == 16) {
      addr[0] == 1'b0;
    } else if (data_width == 64) {
      addr[2:0] == 3'b000;
    } else if (data_width == 128) {
      addr[3:0] == 4'b0000;
    } else {
      addr[1:0] == 2'b00;  // can theo word 32 bit (mac dinh)
    }
  }

  // strb = 0 khi doc
  constraint c_strb_read {
    (direction == APB_READ) -> strb == 0;
  }

  // Vung gia tri hop le cua strobe theo do rong du lieu
  constraint c_strb_valid {
    if (data_width == 8) {
      strb inside {[0:1]};
    } else if (data_width == 16) {
      strb inside {[0:3]};
    } else if (data_width == 64) {
      strb inside {[0:255]};
    } else {
      strb inside {[0:15]}; // strobe mac dinh 4 bit cho bus 32 bit
    }
  }

  // Khoang so chu ky idle
  constraint c_idle_cycles {
    delay inside {[0:15]};
    soft resp == APB_OKAY;
    soft resp_delay == 0;
    resp_delay < 50;
  }

  // Constructor
  function new(string name = "apb_seq_item");
    super.new(name);
  endfunction

  // Gia tri PSTRB bat tat ca byte lane cua bus du lieu
  function bit [APB_MAX_STRB_WIDTH-1:0] full_strb();
    return (1 << (data_width / 8)) - 1;
  endfunction

  // Chuyen sang string
  virtual function string convert2string();
    string s;
    s = $sformatf("APB %s: addr=0x%08h", direction.name(), addr);
    if (direction == APB_WRITE)
      s = {s, $sformatf(" wdata=0x%08h strb=0x%01h", data, strb)};
    else
      s = {s, $sformatf(" rdata=0x%08h", rdata)};
    s = {s, $sformatf(" resp=%s prot=0x%01h idle=%0d",
                       resp.name(), prot, delay)};
    return s;
  endfunction

  // do_copy
  virtual function void do_copy(uvm_object rhs);
    apb_seq_item rhs_;
    if (!$cast(rhs_, rhs))
      `uvm_fatal("APB_SEQ_ITEM", "Cast failed in do_copy")
    super.do_copy(rhs);
    this.addr        = rhs_.addr;
    this.data        = rhs_.data;
    this.direction   = rhs_.direction;
    this.strb        = rhs_.strb;
    this.prot        = rhs_.prot;
    this.delay = rhs_.delay;
    this.rdata       = rhs_.rdata;
    this.resp        = rhs_.resp;
    this.resp_delay  = rhs_.resp_delay;
    this.aborted     = rhs_.aborted;
    this.inject      = rhs_.inject;
    this.addr_width  = rhs_.addr_width;
    this.data_width  = rhs_.data_width;
  endfunction

  // do_print
  virtual function void do_print(uvm_printer printer);
    super.do_print(printer);
    printer.print_string("direction",  direction.name());
    printer.print_string("addr",       $sformatf("0x%0h", addr));
    printer.print_string("data",       $sformatf("0x%0h", data));
    printer.print_string("strb",       $sformatf("0x%0h", strb));
    printer.print_string("prot",       $sformatf("%0d", prot));
    printer.print_string("delay",      $sformatf("%0d", delay));
    printer.print_string("rdata",      $sformatf("0x%0h", rdata));
    printer.print_string("resp",       resp.name());
    printer.print_string("resp_delay", $sformatf("%0d", resp_delay));
    printer.print_string("aborted",    $sformatf("%0d", aborted));
    printer.print_string("inject",     inject.name());
  endfunction

  // do_compare (cac truong request; response do scoreboard so)
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    apb_seq_item rhs_;
    if (!$cast(rhs_, rhs))
      return 0;
    return (super.do_compare(rhs, comparer) &&
            this.addr      == rhs_.addr      &&
            this.data      == rhs_.data      &&
            this.direction == rhs_.direction &&
            this.strb      == rhs_.strb      &&
            this.prot      == rhs_.prot);
  endfunction

endclass : apb_seq_item

`endif // APB_SEQ_ITEM_SV
