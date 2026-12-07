// Functional coverage APB, lay mau tu monitor.

`ifndef APB_COVERAGE_SV
`define APB_COVERAGE_SV

class apb_coverage extends uvm_subscriber #(apb_seq_item);

  `uvm_component_utils(apb_coverage)

  // Cau hinh (config_db "cov_apb4" / "cov_data_width", apb_env dat truoc khi tao collector)
  bit          apb4       = 1;
  int unsigned data_width = 32;

  // Gia tri lay mau
  apb_seq_item item;
  int unsigned strb_kind;   // 0: khong lane nao, 1: mot lane, 2: vai lane, 3: tat ca lane
  int unsigned data_kind;   // 0: toan 0, 1: toan 1, 2: lan lon (chi tinh lane duoc ghi)
  int unsigned prot_v;

  apb_direction_e prev_direction;
  bit             has_prev;

  covergroup apb_transfer_cg;
    option.per_instance = 1;
    cp_direction: coverpoint item.direction { bins read = {APB_READ}; bins write = {APB_WRITE}; }
    cp_response:  coverpoint item.resp      { bins okay = {APB_OKAY}; bins slverr = {APB_SLVERR}; }
    cp_addr_align: coverpoint (item.addr % (data_width / 8) == 0) { bins aligned = {1}; bins unaligned = {0}; }
    cp_wdata: coverpoint data_kind iff (item.direction == APB_WRITE) {
      bins all_zero = {0}; bins all_ones = {1}; bins mixed = {2};
    }
    cp_idle: coverpoint item.delay {
      bins back2back = {0}; bins one = {1}; bins two = {2}; bins short_gap = {[3:5]}; bins long_gap = {[6:$]};
    }
    cp_wait: coverpoint item.resp_delay {
      bins none = {0}; bins one = {1}; bins few = {[2:3]}; bins many = {[4:$]};
    }
    cx_dir_resp: cross cp_direction, cp_response;
    cx_dir_wait: cross cp_direction, cp_wait;
  endgroup

  covergroup apb4_cg;
    option.per_instance = 1;
    cp_strb: coverpoint strb_kind iff (item.direction == APB_WRITE) {
      bins no_lane = {0}; bins one_lane = {1}; bins some_lanes = {2}; bins all_lanes = {3};
    }
    cp_prot: coverpoint prot_v { bins prot[] = {[0:7]}; }
    cx_dir_prot: cross item.direction, cp_prot;
  endgroup

  covergroup apb_back2back_cg;
    option.per_instance = 1;
    cp_prev_dir: coverpoint prev_direction { bins read = {APB_READ}; bins write = {APB_WRITE}; }
    cp_curr_dir: coverpoint item.direction { bins read = {APB_READ}; bins write = {APB_WRITE}; }
    cx_b2b: cross cp_prev_dir, cp_curr_dir;
  endgroup

  // covergroup nhung ben trong duoc tao trong new(): nen doc cau hinh o day
  function new(string name = "apb_coverage", uvm_component parent);
    super.new(name, parent);
    void'(uvm_config_db#(bit)::get(this, "", "cov_apb4", apb4));
    void'(uvm_config_db#(int unsigned)::get(this, "", "cov_data_width", data_width));
    apb_transfer_cg  = new();
    apb_back2back_cg = new();
    apb_transfer_cg.set_inst_name({get_full_name(), ".apb_transfer_cg"});
    apb_back2back_cg.set_inst_name({get_full_name(), ".apb_back2back_cg"});
    if (apb4) begin
      apb4_cg = new();
      apb4_cg.set_inst_name({get_full_name(), ".apb4_cg"});
    end
  endfunction

  virtual function void write(apb_seq_item t);
    int unsigned lanes = data_width / 8, n = 0;
    bit zero = 1, ones = 1;
    item = t;
    for (int i = 0; i < lanes; i++) begin
      bit on = apb4 ? t.strb[i] : 1'b1;
      if (on) begin
        n++;
        if (t.data[i*8 +: 8] != 8'h00) zero = 0;
        if (t.data[i*8 +: 8] != 8'hFF) ones = 0;
      end
    end
    strb_kind = (n == 0) ? 0 : (n == lanes) ? 3 : (n == 1) ? 1 : 2;
    data_kind = zero ? 0 : ones ? 1 : 2;
    prot_v    = t.prot;
    apb_transfer_cg.sample();
    if (apb4) apb4_cg.sample();
    if (has_prev && t.delay == 0) apb_back2back_cg.sample();
    prev_direction = t.direction;
    has_prev = 1;
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), $sformatf("[COV] apb_transfer_cg  %6.2f%%", apb_transfer_cg.get_inst_coverage()), UVM_LOW)
    if (apb4)
      `uvm_info(get_type_name(), $sformatf("[COV] apb4_cg          %6.2f%%", apb4_cg.get_inst_coverage()), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("[COV] apb_back2back_cg %6.2f%%", apb_back2back_cg.get_inst_coverage()), UVM_LOW)
  endfunction

endclass : apb_coverage

`endif // APB_COVERAGE_SV
