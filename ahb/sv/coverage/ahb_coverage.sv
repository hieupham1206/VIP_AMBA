`ifndef AHB_COV_SV
`define AHB_COV_SV

// Functional coverage AHB, lay mau tu monitor (moi item la mot beat NONSEQ /
// SEQ). Bin theo cau hinh do ahb_env dat truoc build_phase (data_width), nen
// bin nao cung dat duoc tren bus da cau hinh va so % bao ra la muc dong
// coverage that.
//   ahb_transfer_cg   HTRANS, chieu, HBURST, HSIZE, HRESP, HMASTLOCK,
//                     du lieu ghi, cac cross
//   ahb_timing_cg     wait state, khoang IDLE truoc NONSEQ, so chu ky BUSY
//                     truoc beat SEQ, loai burst x wait state
//   ahb_back2back_cg  cap chieu cua hai transfer lien tiep

class ahb_coverage extends uvm_subscriber #(ahb_seq_item);
  `uvm_component_utils(ahb_coverage)

  // Cau hinh (config_db "cov_data_width", ahb_env dat truoc khi tao collector)
  int unsigned data_width = 32;

  // Gia tri lay mau
  ahb_seq_item item;
  int unsigned size_v;
  int unsigned data_kind;   // 0: toan 0, 1: toan 1, 2: lan lon (chi tinh lane dang dung)

  ahb_direction_e prev_write;
  bit             has_prev;

  covergroup ahb_transfer_cg (int max_size);
    option.per_instance = 1;
    cp_trans: coverpoint item.trans { bins nonseq = {AHB_NONSEQ}; bins seq = {AHB_SEQ}; }
    cp_write: coverpoint item.direction { bins read = {AHB_READ}; bins write = {AHB_WRITE}; }
    cp_burst: coverpoint item.burst {
      bins single = {AHB_SINGLE}; bins incr = {AHB_INCR};
      bins wrap4  = {AHB_WRAP4};  bins incr4  = {AHB_INCR4};
      bins wrap8  = {AHB_WRAP8};  bins incr8  = {AHB_INCR8};
      bins wrap16 = {AHB_WRAP16}; bins incr16 = {AHB_INCR16};
    }
    cp_size: coverpoint size_v { bins size[] = {[0:max_size]}; }
    cp_resp: coverpoint item.resp { bins okay = {AHB_OKAY}; bins error = {AHB_ERROR}; }
    cp_lock: coverpoint item.lock { bins unlocked = {0}; bins locked = {1}; }
    cp_wdata: coverpoint data_kind iff (item.direction == AHB_WRITE) {
      bins all_zero = {0}; bins all_ones = {1}; bins mixed = {2};
    }
    cx_write_trans: cross cp_write, cp_trans;
    cx_burst_size:  cross cp_burst, cp_size;
    cx_burst_write: cross cp_burst, cp_write;
    cx_write_resp:  cross cp_write, cp_resp;
    cx_write_lock:  cross cp_write, cp_lock;
  endgroup

  covergroup ahb_timing_cg;
    option.per_instance = 1;
    cp_wait: coverpoint item.resp_delay { bins none = {0}; bins one = {1}; bins two = {2}; bins many = {[3:$]}; }
    cp_idle: coverpoint item.delay iff (item.trans == AHB_NONSEQ) {
      bins back2back = {0}; bins short_gap = {[1:2]}; bins mid_gap = {[3:5]}; bins long_gap = {[6:$]};
    }
    cp_busy: coverpoint item.busy_cycles iff (item.trans == AHB_SEQ) {
      bins none = {0}; bins one = {1}; bins several = {[2:$]};
    }
    cp_burst_len: coverpoint item.burst {
      bins single = {AHB_SINGLE}; bins incr_undef = {AHB_INCR};
      bins len4 = {AHB_WRAP4, AHB_INCR4}; bins len8 = {AHB_WRAP8, AHB_INCR8}; bins len16 = {AHB_WRAP16, AHB_INCR16};
    }
    cx_burst_wait: cross cp_burst_len, cp_wait;
  endgroup

  covergroup ahb_back2back_cg;
    option.per_instance = 1;
    cp_prev_dir: coverpoint prev_write { bins read = {AHB_READ}; bins write = {AHB_WRITE}; }
    cp_curr_dir: coverpoint item.direction { bins read = {AHB_READ}; bins write = {AHB_WRITE}; }
    cx_b2b: cross cp_prev_dir, cp_curr_dir;
  endgroup

  // covergroup nhung ben trong duoc tao trong new(): nen doc cau hinh o day
  function new(string name = "ahb_coverage", uvm_component parent = null);
    super.new(name, parent);
    void'(uvm_config_db#(int unsigned)::get(this, "", "cov_data_width", data_width));
    ahb_transfer_cg  = new($clog2(data_width / 8));
    ahb_timing_cg    = new();
    ahb_back2back_cg = new();
    ahb_transfer_cg.set_inst_name({get_full_name(), ".ahb_transfer_cg"});
    ahb_timing_cg.set_inst_name({get_full_name(), ".ahb_timing_cg"});
    ahb_back2back_cg.set_inst_name({get_full_name(), ".ahb_back2back_cg"});
  endfunction

  virtual function void write(ahb_seq_item t);
    int unsigned nb, lane;
    bit zero = 1, ones = 1;
    if (!(t.trans inside {AHB_NONSEQ, AHB_SEQ})) return;
    item   = t;
    size_v = t.size;
    nb     = 1 << t.size;
    lane   = t.addr % (data_width / 8);
    for (int i = 0; i < nb; i++) begin
      if (t.wdata[(lane + i)*8 +: 8] != 8'h00) zero = 0;
      if (t.wdata[(lane + i)*8 +: 8] != 8'hFF) ones = 0;
    end
    data_kind = zero ? 0 : ones ? 1 : 2;
    ahb_transfer_cg.sample();
    ahb_timing_cg.sample();
    if (has_prev) ahb_back2back_cg.sample();
    prev_write = t.direction;
    has_prev   = 1;
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), $sformatf("[COV] ahb_transfer_cg  %6.2f%%", ahb_transfer_cg.get_inst_coverage()), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("[COV] ahb_timing_cg    %6.2f%%", ahb_timing_cg.get_inst_coverage()), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("[COV] ahb_back2back_cg %6.2f%%", ahb_back2back_cg.get_inst_coverage()), UVM_LOW)
  endfunction

endclass : ahb_coverage

`endif // AHB_COV_SV
