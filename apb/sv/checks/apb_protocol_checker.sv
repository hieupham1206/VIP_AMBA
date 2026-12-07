// Protocol checker APB (ARM IHI 0024C).

`ifndef APB_PROTOCOL_CHECKER_SV
`define APB_PROTOCOL_CHECKER_SV

class apb_protocol_checker extends uvm_component;

  `uvm_component_utils(apb_protocol_checker)

  // Cau hinh cua bus dang quan sat (bat/tat rule, phien ban APB, strict mode)
  apb_agent_cfg cfg;

  // Virtual interface
  virtual apb_if vif;

  // Theo doi trang thai ben trong
  bit in_setup_phase;
  bit in_access_phase;
  bit [APB_MAX_ADDR_WIDTH-1:0] saved_paddr;
  bit                          saved_pwrite;
  bit [APB_MAX_DATA_WIDTH-1:0] saved_pwdata;
  bit [APB_MAX_STRB_WIDTH-1:0] saved_pstrb;
  bit [2:0]                    saved_pprot;
  bit                          saved_psel;
  int unsigned                 pready_wait_cnt;
  bit                          prev_access_wait;  // chu ky truoc: ACCESS voi PREADY=0
  bit                          prev_complete;     // chu ky truoc: ACCESS voi PREADY=1
  bit                          have_last;         // da co transfer xong ke tu reset
  bit [APB_MAX_ADDR_WIDTH-1:0] last_paddr;        // PADDR / PWRITE cua transfer xong gan nhat
  bit                          last_pwrite;
  bit                          idle_hold_seen;    // da bao IDLE_ADDR_HOLD trong khoang idle nay

  // Bo dem loi
  int unsigned error_count = 0;
  int unsigned warn_count  = 0;
  int unsigned rule_errors[string];
  int unsigned rule_warnings[string];

  // Constructor
  function new(string name = "apb_protocol_checker", uvm_component parent);
    super.new(name, parent);
  endfunction

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_type_name(), "apb_agent_cfg not found in config_db")
    vif = cfg.resolve_vif(this);
    if (vif == null)
      `uvm_fatal(get_type_name(), "Virtual interface not set")
  endfunction

  // Rule cau hinh: bus du lieu va dia chi APB rong toi da 32 bit
  // (IHI 0024C 2.1, 2.1.1)
  virtual function void start_of_simulation_phase(uvm_phase phase);
    super.start_of_simulation_phase(phase);
    check_rule("APB_BUS_WIDTH", cfg.data_width inside {8, 16, 32} && cfg.addr_width <= 32,
               $sformatf("APB bus of %0d data bits / %0d address bits: the data bus is 8, 16 or 32 bits and the address up to 32 bits",
                         cfg.data_width, cfg.addr_width));
  endfunction

  // Run phase: chay tat ca cac thread kiem tra
  virtual task run_phase(uvm_phase phase);
    // Doi reset nha ra
    @(posedge vif.PRESETn);

    fork
      monitor_fsm();
      check_reset_values();
    join_none
  endtask

  // Monitor FSM chinh - theo doi trang thai APB va kiem tra rule
  virtual task monitor_fsm();
    forever begin
      @(vif.monitor_cb);

      // Bo qua kiem tra trong luc reset
      if (!vif.PRESETn) begin
        in_setup_phase  = 0;
        in_access_phase = 0;
        pready_wait_cnt = 0;
        prev_access_wait = 0;
        prev_complete    = 0;
        have_last        = 0;
        continue;
      end

      // Kiem tra X/Z (rule 13-20)
      check_no_x_signals();

      // ACCESS phai di sau SETUP hoac sau ACCESS dang cho (khong co IDLE -> ACCESS)
      if (cfg.chk_penable_setup && vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b1)
        check_rule("PENABLE_SETUP_DEASSERT", in_setup_phase || prev_access_wait,
                   "ACCESS (PENABLE=1) without a preceding SETUP cycle with PENABLE=0");

      // ACCESS dang cho phai tiep tuc: giu PSEL va PENABLE toi khi co PREADY
      if (cfg.chk_transfer_aborted && prev_access_wait) begin
        check_rule("TRANSFER_ABORTED", vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b1,
                   "PSEL/PENABLE de-asserted before PREADY completed the transfer");
      end

      // Sau transfer xong PENABLE phai xuong THAP (IDLE hoac SETUP tiep theo)
      if (cfg.chk_penable_one_cycle && prev_complete) begin
        check_rule("PENABLE_ONE_CYCLE", vif.monitor_cb.PENABLE !== 1'b1,
                   "PENABLE not de-asserted in the cycle after the completed ACCESS");
      end
      // Khuyen nghi (ghi chu cua IHI 0024C 3.1.2): sau transfer, address va write khong doi
      // ma giu toi lan truy cap ke. Chi xet o output cua bridge (bus point-to-point):
      // tren bus rieng cua tung slave, PADDR dung chung se theo transfer cua cac slave khac.
      if (vif.sva_penable_needs_psel && have_last && vif.monitor_cb.PSEL === 1'b0) begin
        if (!idle_hold_seen && (vif.monitor_cb.PADDR !== last_paddr || vif.monitor_cb.PWRITE !== last_pwrite)) begin
          idle_hold_seen = 1;
          check_rec("IDLE_ADDR_HOLD", 1'b0, $sformatf("PADDR/PWRITE changed after the transfer to 0x%08h before the next access", last_paddr));
        end
      end else begin
        idle_hold_seen = 0;
      end
      if (vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b1 && vif.monitor_cb.PREADY === 1'b1) begin
        have_last   = 1;
        last_paddr  = vif.monitor_cb.PADDR;
        last_pwrite = vif.monitor_cb.PWRITE;
      end

      prev_access_wait = vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b1 && vif.monitor_cb.PREADY !== 1'b1;
      prev_complete    = vif.monitor_cb.PSEL === 1'b1 && vif.monitor_cb.PENABLE === 1'b1 && vif.monitor_cb.PREADY === 1'b1;

      // Theo doi may trang thai
      
      if (cfg.chk_setup_to_access && in_setup_phase) begin
        check_rule("SETUP_TO_ACCESS", vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE, 
                   "SETUP phase must be followed immediately by ACCESS phase");
      end

      if (cfg.chk_pslverr_outside_access) begin   // PSLVERR co trong APB3 va APB4 (IHI 0024C 3.4)
          if (!vif.monitor_cb.PSEL || !vif.monitor_cb.PENABLE || !vif.monitor_cb.PREADY) begin
              if (vif.monitor_cb.PSLVERR === 1'b1) begin
                  check_rec("PSLVERR_OUTSIDE_ACCESS", 1'b0, "PSLVERR should be LOW unless in ACCESS phase with PREADY=1");
              end
          end
      end

      // Nhan dien SETUP phase
      if (vif.monitor_cb.PSEL && !vif.monitor_cb.PENABLE) begin
        // Vao SETUP phase
        in_setup_phase = 1;
        in_access_phase = 0;
        pready_wait_cnt = 0;

        // Luu tin hieu de kiem tra on dinh
        saved_paddr  = vif.monitor_cb.PADDR;
        saved_pwrite = vif.monitor_cb.PWRITE;
        saved_pwdata = vif.monitor_cb.PWDATA;
        saved_pstrb  = vif.monitor_cb.PSTRB;
        saved_pprot  = vif.monitor_cb.PPROT;
        saved_psel   = vif.monitor_cb.PSEL;

        // Rule 12: can dia chi
        if (cfg.chk_paddr_alignment) begin
          int align_bytes = (cfg.data_width > 0) ? (cfg.data_width / 8) : 4;
          bit is_aligned = (align_bytes <= 1) ? 1'b1 : ((vif.monitor_cb.PADDR & (align_bytes - 1)) == 0);
          check_rec("PADDR_ALIGNMENT",
                     is_aligned,
                     $sformatf("PADDR=0x%08h is not %0d-bit aligned", vif.monitor_cb.PADDR, align_bytes * 8));
        end
      end

      // Nhan dien ACCESS phase
      if (vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE) begin
        // ACCESS khong di sau SETUP hay ACCESS dang cho thi da bi bao roi
        // (PENABLE_SETUP_DEASSERT); lay gia tri cua no lam moc thay vi bao
        // moi tin hieu deu doi so voi transfer truoc
        if (!in_setup_phase && !in_access_phase) begin
          saved_paddr  = vif.monitor_cb.PADDR;
          saved_pwrite = vif.monitor_cb.PWRITE;
          saved_pwdata = vif.monitor_cb.PWDATA;
          saved_pstrb  = vif.monitor_cb.PSTRB;
          saved_pprot  = vif.monitor_cb.PPROT;
          saved_psel   = vif.monitor_cb.PSEL;
        end
        in_access_phase = 1;
        in_setup_phase  = 0;

        // Rule 2: PADDR giu nguyen trong ACCESS
        if (cfg.chk_paddr_stable) begin
          check_rule("PADDR_STABLE_IN_ACCESS",
                     vif.monitor_cb.PADDR == saved_paddr,
                     $sformatf("PADDR changed: 0x%08h -> 0x%08h", saved_paddr, vif.monitor_cb.PADDR));
        end

        // Rule 3: PWRITE giu nguyen trong ACCESS
        if (cfg.chk_pwrite_stable) begin
          check_rule("PWRITE_STABLE_IN_ACCESS",
                     vif.monitor_cb.PWRITE == saved_pwrite,
                     "PWRITE changed during ACCESS phase");
        end

        // Rule 4: PWDATA giu nguyen trong ACCESS ghi
        if (cfg.chk_pwdata_stable && saved_pwrite) begin
          check_rule("PWDATA_STABLE_IN_ACCESS",
                     vif.monitor_cb.PWDATA == saved_pwdata,
                     $sformatf("PWDATA changed: 0x%08h -> 0x%08h", saved_pwdata, vif.monitor_cb.PWDATA));
        end

        // Kiem tra rieng cua APB4
        if (cfg.apb_version == APB4) begin
          // Rule 10: PPROT giu nguyen trong ACCESS
          if (cfg.chk_pprot_stable) begin
            check_rule("PPROT_STABLE_IN_ACCESS",
                       vif.monitor_cb.PPROT == saved_pprot,
                       "PPROT changed during ACCESS phase");
          end

          // Rule 11: PSTRB giu nguyen trong ACCESS
          if (cfg.chk_pstrb_stable) begin
            check_rule("PSTRB_STABLE_IN_ACCESS",
                       vif.monitor_cb.PSTRB == saved_pstrb,
                       "PSTRB changed during ACCESS phase");
          end

          // Rule 9: PSTRB=0 khi doc
          if (cfg.chk_pstrb_read_zero && !vif.monitor_cb.PWRITE) begin
            check_rule("PSTRB_READ_ZERO",
                       vif.monitor_cb.PSTRB == '0,
                       $sformatf("PSTRB=0x%01h during read (should be 0)", vif.monitor_cb.PSTRB));
          end
        end

        // Rule 21: PREADY timeout
        if (cfg.chk_pready_timeout) begin
          if (!vif.monitor_cb.PREADY) begin
            pready_wait_cnt++;
            check_rule("PREADY_TIMEOUT",
                       pready_wait_cnt < cfg.pready_timeout,
                       $sformatf("PREADY not asserted within %0d cycles", cfg.pready_timeout));
            
            // Rule: PSLVERR nen bang 0 neu PREADY bang 0
            if (cfg.chk_pslverr_before_pready && vif.monitor_cb.PSLVERR === 1'b1) begin
                check_rec("PSLVERR_BEFORE_PREADY", 1'b0, "PSLVERR asserted while PREADY is 0");
            end
          end
        end

        // Transfer xong khi PREADY len
        if (vif.monitor_cb.PREADY) begin
          // Rule 7: PENABLE mot chu ky (ha xuong sau PREADY)
          // Kiem tra o canh clock tiep theo
          in_access_phase = 0;
          pready_wait_cnt = 0;
        end
      end

      // Rule 8: PSEL phai bat truoc PENABLE
      // Chi xet tren bus point-to-point: interconnect co the phat PENABLE toi moi completer,
      // nen tren bus rieng cua tung completer PENABLE=1 khi PSEL=0 la hop le (cung co voi SVA cua interface)
      if (cfg.chk_psel_before_pen && vif.sva_penable_needs_psel) begin
        check_rule("PSEL_MINIMUM_SETUP",
                   !(vif.monitor_cb.PENABLE && !vif.monitor_cb.PSEL),
                   "PENABLE asserted without PSEL");
      end

      // Rule 7: PENABLE nen ha xuong sau khi transfer xong
      if (cfg.chk_penable_one_cycle && vif.sva_penable_needs_psel && !in_access_phase && !in_setup_phase) begin
        // O trang thai IDLE, PENABLE nen bang 0
        if (vif.monitor_cb.PSEL == 0) begin
          check_rule("PENABLE_ONE_CYCLE",
                     !vif.monitor_cb.PENABLE,
                     "PENABLE still asserted in IDLE state");
        end
      end
    end
  endtask

  // Kiem tra X/Z cua tin hieu
  virtual task check_no_x_signals();
    // Rule 13: khong X tren PSEL
    if (cfg.chk_no_x_psel) begin
      check_rule("NO_X_PSEL",
                 !$isunknown(vif.monitor_cb.PSEL),
                 "PSEL has X/Z value");
    end

    // Rule 14: khong X tren PENABLE
    if (cfg.chk_no_x_penable) begin
      check_rule("NO_X_PENABLE",
                 !$isunknown(vif.monitor_cb.PENABLE),
                 "PENABLE has X/Z value");
    end

    // Chi kiem tra tin hieu du lieu khi PSEL dang bat
    if (vif.monitor_cb.PSEL === 1'b1) begin
      // Rule 15: khong X tren PADDR
      if (cfg.chk_no_x_paddr) begin
        check_rule("NO_X_PADDR",
                   !$isunknown(vif.monitor_cb.PADDR),
                   "PADDR has X/Z value when PSEL active");
      end

      // Rule 16: khong X tren PWRITE
      if (cfg.chk_no_x_pwrite) begin
        check_rule("NO_X_PWRITE",
                   !$isunknown(vif.monitor_cb.PWRITE),
                   "PWRITE has X/Z value when PSEL active");
      end

      // Khong X tren PPROT / PSTRB (APB4)
      if (cfg.apb_version == APB4 && cfg.chk_no_x_pprot) begin
        check_rule("NO_X_PPROT", !$isunknown(vif.monitor_cb.PPROT), "PPROT has X/Z value when PSEL active");
      end
      if (cfg.apb_version == APB4 && cfg.chk_no_x_pstrb && vif.monitor_cb.PWRITE === 1'b1) begin
        check_rule("NO_X_PSTRB", !$isunknown(vif.monitor_cb.PSTRB), "PSTRB has X/Z value during write");
      end

      // Rule 17: khong X tren PWDATA khi ghi
      if (cfg.chk_no_x_pwdata && vif.monitor_cb.PWRITE === 1'b1) begin
        check_rule("NO_X_PWDATA",
                   !$isunknown(vif.monitor_cb.PWDATA),
                   "PWDATA has X/Z value during write");
      end

      // Khi o ACCESS phase va co PREADY
      if (vif.monitor_cb.PENABLE === 1'b1 && vif.monitor_cb.PREADY === 1'b1) begin
        // Rule 18: khong X tren PRDATA khi doc
        // lenh doc nhan loi thi duoc tra du lieu khong hop le (IHI 0024C 3.4)
        if (cfg.chk_no_x_prdata && vif.monitor_cb.PWRITE === 1'b0 && vif.monitor_cb.PSLVERR !== 1'b1) begin
          check_rule("NO_X_PRDATA",
                     !$isunknown(vif.monitor_cb.PRDATA),
                     "PRDATA has X/Z value during read completion");
        end
      end

      // Rule 19: khong X tren PREADY khi PSEL & PENABLE
      if (cfg.chk_no_x_pready && vif.monitor_cb.PENABLE === 1'b1) begin
        check_rule("NO_X_PREADY",
                   !$isunknown(vif.monitor_cb.PREADY),
                   "PREADY has X/Z value during ACCESS");
      end

      // Rule 20: khong X tren PSLVERR khi co PREADY (APB4)
      if (cfg.chk_no_x_pslverr) begin
        if (vif.monitor_cb.PENABLE === 1'b1 && vif.monitor_cb.PREADY === 1'b1) begin
          check_rule("NO_X_PSLVERR",
                     !$isunknown(vif.monitor_cb.PSLVERR),
                     "PSLVERR has X/Z value when PREADY");
        end
      end
    end
  endtask

  // Rule 22: kiem tra gia tri reset
  virtual task check_reset_values();
    int unsigned reset_edges = 0;   // so canh clock thay khi PRESETn THAP
    forever begin
      @(vif.monitor_cb);
      if (vif.PRESETn) begin reset_edges = 0; continue; end
      // gia tri reset kiem tra tu canh clock thu hai cua reset: thiet ke reset dong bo (hoac
      // driver dung clocking block) doi output o canh dau tien sau khi reset duoc bat
      if (++reset_edges >= 2 && cfg.chk_reset_values) begin
        check_rule("RESET_VALUES_PSEL",
                   vif.monitor_cb.PSEL === 1'b0,
                   "PSEL not de-asserted during reset");
        check_rule("RESET_VALUES_PENABLE",
                   vif.monitor_cb.PENABLE === 1'b0,
                   "PENABLE not de-asserted during reset");
      end
    end
  endtask

  // Ham dung chung de kiem tra rule
  virtual function void check_rule(string rule_name, bit condition, string message);
    if (!condition) begin
      error_count++;
      if (!rule_errors.exists(rule_name))
        rule_errors[rule_name] = 0;
      rule_errors[rule_name]++;
      `uvm_error("APB_PROTOCOL_CHECK",
                 $sformatf("[%s] %s (error #%0d)", rule_name, message, rule_errors[rule_name]))
    end
  endfunction

  // So lan bao cua mot rule (ca loi va warning khuyen nghi)
  function int unsigned rule_count(string rule_name);
    return (rule_errors.exists(rule_name) ? rule_errors[rule_name] : 0) +
           (rule_warnings.exists(rule_name) ? rule_warnings[rule_name] : 0);
  endfunction

  // Rule muc khuyen nghi: chi warning, tru khi bat strict mode
  function bit strict_mode();
    bit s;
    if ($test$plusargs("VIP_STRICT")) return 1;
    if (uvm_config_db#(bit)::get(null, "*", "vip_strict", s)) return s;
    return cfg.strict_rec;
  endfunction

  virtual function void check_rec(string rule_name, bit condition, string message);
    if (condition) return;
    if (strict_mode()) begin
      check_rule(rule_name, 1'b0, message);
      return;
    end
    warn_count++;
    if (!rule_warnings.exists(rule_name)) rule_warnings[rule_name] = 0;
    rule_warnings[rule_name]++;
    if (rule_warnings[rule_name] <= 5)
      `uvm_warning("APB_PROTOCOL_CHECK",
                   $sformatf("[%s] %s (recommendation; error with +VIP_STRICT)", rule_name, message))
  endfunction

  // Report phase: tong ket cac vi pham giao thuc
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    foreach (rule_warnings[rule_name])
      `uvm_info(get_type_name(), $sformatf("  Recommendation [%s]: %0d occurrences", rule_name, rule_warnings[rule_name]), UVM_LOW)
    if (error_count == 0) begin
      `uvm_info(get_type_name(), "Protocol check PASSED: No violations detected", UVM_LOW)
    end else begin
      `uvm_error(get_type_name(),
                 $sformatf("Protocol check FAILED: %0d total violations", error_count))
      foreach (rule_errors[rule_name]) begin
        `uvm_info(get_type_name(),
                  $sformatf("  Rule [%s]: %0d violations", rule_name, rule_errors[rule_name]), UVM_LOW)
      end
    end
  endfunction

endclass : apb_protocol_checker

`endif // APB_PROTOCOL_CHECKER_SV
