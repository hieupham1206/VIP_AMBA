// Co che loi mong doi dung chung cho ca ba VIP.
// vip_expect (+VIP_EXPECT=...): cac loi bat buoc phai xay ra; moi loi duoc bao
// la BUG DETECTED, loi nao khong xay ra thi test fail.
// vip_waive (+VIP_WAIVE=...): vi pham da biet cua thiet ke duoc kiem tra ma
// test khong xet toi; chi bao warning va khong bat buoc phai xay ra.

class vip_expect_catcher extends uvm_report_catcher;
  string       tokens[$];
  int unsigned hits[string];
  string       waived[$];
  int unsigned waive_hits[string];
  int unsigned n_expected;
  int unsigned n_waived;
  int unsigned n_unexpected;

  function new(string name = "vip_expect_catcher");
    super.new(name);
  endfunction

  static function void split(string csv, ref string q[$]);
    string cur = "";
    for (int i = 0; i <= csv.len(); i++) begin
      if (i == csv.len() || csv[i] == "," || csv[i] == " ") begin
        bit dup = 0;
        foreach (q[j]) if (q[j] == cur) dup = 1;
        if (cur != "" && !dup) q.push_back(cur);
        cur = "";
      end else begin
        cur = {cur, csv[i]};
      end
    end
  endfunction

  function void add_tokens(string csv);
    split(csv, tokens);
    foreach (tokens[i]) if (!hits.exists(tokens[i])) hits[tokens[i]] = 0;
  endfunction

  function void add_waivers(string csv);
    split(csv, waived);
    foreach (waived[i]) if (!waive_hits.exists(waived[i])) waive_hits[waived[i]] = 0;
  endfunction

  static function bit contains(string s, string sub);
    if (sub.len() == 0 || sub.len() > s.len()) return 0;
    for (int i = 0; i + sub.len() <= s.len(); i++)
      if (s.substr(i, i + sub.len() - 1) == sub) return 1;
    return 0;
  endfunction

  function action_e catch();
    string id, msg;
    if (get_severity() != UVM_ERROR) return THROW;
    id  = get_id();
    msg = get_message();
    if (id == "VIP_EXPECT_MISS") return THROW;
    foreach (tokens[i]) begin
      if (id == tokens[i] || contains(msg, {"[", tokens[i], "]"})) begin
        hits[tokens[i]]++;
        n_expected++;
        set_severity(UVM_INFO);
        set_message({"EXPECTED ", id, ": ", msg});
        set_id("VIP_EXPECTED");
        set_verbosity(UVM_LOW);
        return THROW;
      end
    end
    foreach (waived[i]) begin
      if (id == waived[i] || contains(msg, {"[", waived[i], "]"})) begin
        waive_hits[waived[i]]++;
        n_waived++;
        if (waive_hits[waived[i]] > 5) return CAUGHT;   // chi dem, khong in lai
        set_severity(UVM_WARNING);
        set_message({"WAIVED ", id, ": ", msg});
        set_id("VIP_WAIVED");
        return THROW;
      end
    end
    // Tom tat cuoi test cua cac component ma moi loi deu la mong doi hoac duoc waive
    if (n_expected + n_waived > 0 && n_unexpected == 0 && contains(msg, "FAILED")) begin
      set_severity(UVM_INFO);
      set_message({"EXPECTED SUMMARY ", id, ": ", msg});
      set_id("VIP_EXPECTED");
      return THROW;
    end
    n_unexpected++;
    return THROW;
  endfunction
endclass : vip_expect_catcher

// Component di kem: cai catcher mot lan cho moi mo phong va
// kiem tra o report phase rang moi loi mong doi deu da xay ra.
class vip_expect_monitor extends uvm_component;
  vip_expect_catcher catcher;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Goi tu build_phase cua env moi VIP; chi lan goi dau tien moi cai.
  static function void install(uvm_component parent);
    bit    done;
    string spec = "", waive = "";
    string cfg_spec;
    vip_expect_monitor mon;
    if (uvm_resource_db#(bit)::read_by_name("vip_expect", "installed", done, null) && done) return;
    uvm_resource_db#(bit)::set("vip_expect", "installed", 1, null);
    void'($value$plusargs("VIP_EXPECT=%s", spec));
    if (uvm_config_db#(string)::get(null, "*", "vip_expect", cfg_spec))
      spec = (spec == "") ? cfg_spec : {spec, ",", cfg_spec};
    void'($value$plusargs("VIP_WAIVE=%s", waive));
    if (uvm_config_db#(string)::get(null, "*", "vip_waive", cfg_spec))
      waive = (waive == "") ? cfg_spec : {waive, ",", cfg_spec};
    if (spec == "" && waive == "") return;
    mon = new("vip_expect", parent);
    mon.catcher = new("vip_expect_catcher");
    mon.catcher.add_tokens(spec);
    mon.catcher.add_waivers(waive);
    uvm_report_cb::add(null, mon.catcher);
    if (spec != "")
      mon.uvm_report_info("VIP_EXPECT", $sformatf("expected errors: %p", mon.catcher.tokens), UVM_NONE);
    if (waive != "")
      mon.uvm_report_info("VIP_EXPECT", $sformatf("waived rules: %p", mon.catcher.waived), UVM_NONE);
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    foreach (catcher.tokens[i]) begin
      string t = catcher.tokens[i];
      if (catcher.hits[t] > 0)
        `uvm_info("VIP_EXPECT", $sformatf("BUG DETECTED: %s (x%0d)", t, catcher.hits[t]), UVM_NONE)
      else
        `uvm_error("VIP_EXPECT_MISS", $sformatf("Expected error '%s' was NOT detected", t))
    end
    foreach (catcher.waived[i])
      `uvm_info("VIP_EXPECT", $sformatf("WAIVED: %s (x%0d)", catcher.waived[i], catcher.waive_hits[catcher.waived[i]]), UVM_NONE)
    `uvm_info("VIP_EXPECT", $sformatf("Expected errors: %0d, waived: %0d, unexpected errors: %0d",
              catcher.n_expected, catcher.n_waived, catcher.n_unexpected), UVM_NONE)
  endfunction
endclass : vip_expect_monitor
