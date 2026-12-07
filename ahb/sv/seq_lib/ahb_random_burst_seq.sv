`ifndef AHB_RANDOM_BURST_SEQ_SV
`define AHB_RANDOM_BURST_SEQ_SV

// Traffic AHB constrained-random
//   Moi burst chon ngau nhien loai (SINGLE, INCR 1-8 beat, INCR4/8/16,
//   WRAP4/8/16), size ngau nhien toi do rong bus, chieu ngau nhien, va
//   chu ky BUSY truoc mot so beat SEQ. Moi burst nam trong cac cua so nho
//   (mac dinh 512 byte, can 1KB), nen lenh doc hay trung byte da duoc ghi
//   truoc do bang loai burst va size khac - scoreboard so tung byte nhu vay.
class ahb_random_burst_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_random_burst_seq)

  rand int unsigned num_bursts;
  rand int unsigned window;              // so byte moi cua so, luy thua cua 2, <= 1KB
  rand int unsigned busy_pct;            // xac suat (%) co BUSY truoc beat SEQ
  rand int unsigned max_busy;
  rand int unsigned write_pct;
  rand int unsigned max_idle;            // so chu ky IDLE truoc burst: 0..max_idle (item.delay)
  int unsigned      data_bytes = 4;      // do rong bus tinh bang byte (gioi han HSIZE; lay tu agent)
  int unsigned      max_bytes  = 0;      // transfer lon nhat (byte) ma thiet ke nhan (0 = bang do rong bus)
  int unsigned      min_bytes  = 1;      // transfer nho nhat (byte) ma thiet ke nhan
  bit [31:0]        bases[$]   = '{32'h0000_1000};  // dia chi goc cua cac cua so (can 1KB)

  constraint c_defaults {
    soft num_bursts == 40;  soft window == 512;  window inside {64, 128, 256, 512, 1024};
    soft busy_pct == 30;  busy_pct <= 100;  soft max_busy == 2;  max_busy inside {[1:8]};
    soft write_pct == 50;  write_pct <= 100;  soft max_idle == 0;
  }

  // thong ke
  int unsigned  n_beats, n_busy, n_bursts_by_type[ahb_burst_e];

  function new(string name = "ahb_random_burst_seq");
    super.new(name);
    num_bursts = 40;  window = 512;  busy_pct = 30;  max_busy = 2;  write_pct = 50;  max_idle = 0;
  endfunction

  virtual task body();
    if (get_cfg() != null) data_bytes = bus_bytes();
    for (int b = 0; b < num_bursts; b++) begin
      ahb_burst_e  bt;
      int unsigned len, nb, max_size, sz, total;
      bit [31:0]   base, start, blk, a;
      ahb_direction_e  wr;
      int unsigned idle = $urandom_range(0, max_idle);

      // loai va do dai burst
      bt  = ahb_burst_e'($urandom_range(0, 7));
      case (bt)
        AHB_SINGLE:            len = 1;
        AHB_INCR:              len = $urandom_range(1, 8);
        AHB_INCR4, AHB_WRAP4:  len = 4;
        AHB_INCR8, AHB_WRAP8:  len = 8;
        default:               len = 16;
      endcase
      // kich thuoc transfer: tu 8 bit toi do rong bus
      max_size = $clog2((max_bytes != 0 && max_bytes < data_bytes) ? max_bytes : data_bytes);
      sz  = $urandom_range((min_bytes > 1) ? $clog2(min_bytes) : 0, max_size);
      nb  = 1 << sz;
      total = len * nb;
      wr  = ($urandom_range(0, 99) < write_pct) ? AHB_WRITE : AHB_READ;
      base = bases[$urandom_range(0, bases.size() - 1)];

      // dia chi bat dau, can theo size, giu burst nam trong cua so
      if (bt inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16}) begin
        start = base + ($urandom_range(0, window / nb - 1) * nb);      // o dau cung duoc; quay vong trong block cua no
      end else begin
        start = base + ($urandom_range(0, (window - total) / nb) * nb);
      end
      blk = (start / total) * total;
      a   = start;

      for (int i = 0; i < len; i++) begin
        int unsigned busy = 0;
        if (i > 0 && $urandom_range(0, 99) < busy_pct) busy = $urandom_range(1, max_busy);
        req = ahb_seq_item::type_id::create("req");
        start_item(req);
        if (!req.randomize() with {
              addr        == a;
              trans       == ((i == 0) ? AHB_NONSEQ : AHB_SEQ);
              direction       == wr;
              size        == ahb_size_e'(sz);
              burst       == bt;
              busy_cycles == busy;
              delay       == ((i == 0) ? idle : 0);
            })
          `uvm_error(get_type_name(), "Randomization failed")
        finish_item(req);
        n_beats++;
        n_busy += busy;
        // dia chi beat tiep theo
        if (bt inside {AHB_WRAP4, AHB_WRAP8, AHB_WRAP16})
          a = blk + ((a - blk + nb) % total);
        else
          a = a + nb;
      end
      n_bursts_by_type[bt]++;
    end
    `uvm_info(get_type_name(), $sformatf("%0d-bit bus: %0d bursts, %0d beats, %0d BUSY cycles requested", data_bytes * 8, num_bursts, n_beats, n_busy), UVM_LOW)
  endtask
endclass

`endif
