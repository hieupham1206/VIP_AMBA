#!/usr/bin/env bash
# Regression cho cac VIP chay rieng tren Linux (cung test va tieu chi pass voi
# run_full_regression.ps1):  scripts/run_regression.sh [apb ahb ahb_w128 axi axi_w128 amba]
# Ket qua nam trong regression/results/ (summary_sh.txt).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/regression/results"
SEEDS="${SEEDS:-12345 1 2 3}"
BASE_SEED=12345
SUITES="${*:-apb ahb ahb_w128 axi axi_w128 amba}"
mkdir -p "$OUT"
: > "$OUT/summary_sh.txt"

# dinh nghia bo test: thu muc, top mac dinh, lenh compile, cac test, cac test random
# spec cua test: test[#tag][@top[@plusargs]]  (giong run_full_regression.ps1)
suite_dir()  { case "$1" in apb) echo apb/sim;; ahb|ahb_w128) echo ahb/sim;; axi|axi_w128) echo axi/sim;; amba) echo amba/sim;; esac; }
suite_top()  { case "$1" in apb) echo work.tb_top;; ahb) echo tb_top;; ahb_w128) echo work_w128.tb_ahb_multi;;
                            axi) echo work.tb_top;; axi_w128) echo work_w128.tb_vip;; amba) echo work.amba_tb_top;; esac; }
suite_compile() {
  case "$1" in
    apb) vlib work &&
         vlog -sv -mfcu +acc +incdir+../sv +incdir+../sv/master +incdir+../sv/slave +incdir+../sv/seq_lib +incdir+../sv/checks \
              +incdir+../sv/coverage +incdir+../sv/scoreboard +incdir+../sv/env +incdir+../tests +define+UVM_NO_DPI -cover bcesfx -L work \
              ../sv/apb_pkg.sv ../tb/apb_slave_buggy.sv ../tb/apb_slave_mem.sv ../tb/tb_top.sv ../tb/apb_checker_selftest.sv ;;
    ahb) vlib work && vmap work work &&
         vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_if.sv &&
         vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_pkg.sv &&
         vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ../rtl/ahb_slave_buggy.sv ../rtl/ahb_slave_mem.sv &&
         vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_top.sv ../tb/ahb_checker_selftest.sv ../tb/tb_ahb_multi.sv ;;
    ahb_w128) vlib work_w128 &&
         vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../sv ../sv/ahb_if.sv ../sv/ahb_pkg.sv &&
         vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_ahb_multi.sv ;;
    axi) vlib work &&
         vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx &&
         vlog -work work -f filelist_vip.f -L mtiUvm -timescale 1ns/1ps ;;
    axi_w128) vlib work_w128 &&
         vlog -work work_w128 +define+AXI_IF_DATA_WIDTH=128 +define+AXI_MAX_DATA_WIDTH=128 +incdir+../sv +incdir+../sv/master \
              +incdir+../sv/slave +incdir+../sv/env +incdir+../sv/seq_lib +incdir+../tests -L mtiUvm -timescale 1ns/1ps \
              ../sv/axi_pkg.sv ../sv/axi_if.sv ../tb/tb_vip.sv ;;
    amba) vlib work && vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx ;;
  esac
}
suite_tests() {
  case "$1" in
    apb) echo apb_sanity_test apb_burst_test apb_random_test apb_back2back_test apb_addr_sweep_test apb_regression_test \
              apb_active_slave_test apb_buggy_slave_test apb_vip_sanity_test apb_vip_master_error_test apb_vip_slave_error_test \
              apb_vip_cb_err_inj_test apb_vip_ral_test apb_vip_slave_cb_err_inj_test apb_vip_perf_check_test apb_checker_selftest@work.tb_apb_chk_selftest ;;
    ahb) echo ahb_sanity_test ahb_single_rw_test ahb_buggy_slave_test ahb_wrap_1kb_test ahb_active_slave_test \
              ahb_err_inj_test ahb_active_slave_wait_test ahb_rtl_error_test ahb_cb_err_inj_test ahb_ral_test ahb_slave_seq_test \
              ahb_multi_ral_test@tb_ahb_multi ahb_locked_test ahb_slave_cb_err_inj_test ahb_regression_test ahb_addr_sweep_test ahb_perf_check_test ahb_checker_selftest@tb_ahb_chk_selftest ;;
    ahb_w128) echo 'ahb_multi_ral_test#w128' ;;
    axi) echo axi_sanity_test axi_ooo_test axi_rtl_test axi_mixed_burst_test axi_err_inj_test axi_exclusive_test axi_lite_test \
              axi_unaligned_narrow_test axi_buggy_ram_test@work.tb_top@+AXI_DUT=BUGGY axi_vip_ooo_test@work.tb_vip \
              axi_vip_exclusive_test@work.tb_vip axi_vip_err_resp_test@work.tb_vip 'axi_sanity_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' \
              'axi_mixed_burst_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' 'axi_unaligned_narrow_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' \
              axi_vip_ral_test@work.tb_vip axi_vip_ral_corrupt_test@work.tb_vip axi_vip_slave_seq_test@work.tb_vip \
              axi_vip_slave_cb_err_inj_test@work.tb_vip axi_vip_perf_check_test@work.tb_vip axi_vip_lite_test@work.tb_vip axi_regression_test 'axi_regression_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' axi_checker_selftest@work.tb_axi_chk_selftest ;;
    axi_w128) echo 'axi_vip_ral_test#w128' 'axi_vip_ral_corrupt_test#w128' ;;
    amba) echo amba_system_test 'amba_fault_test#pstrb@work.amba_tb_top@+AMBA_FAULT=PSTRB' \
               'amba_fault_test#pwdata@work.amba_tb_top@+AMBA_FAULT=PWDATA' 'amba_fault_test#hresp@work.amba_tb_top@+AMBA_FAULT=HRESP' ;;
  esac
}
suite_rand() {
  case "$1" in
    apb) echo apb_random_test apb_vip_reset_test@work.tb_top@+VIP_RESET_AT=3003 ;;
    ahb) echo ahb_random_burst_test 'ahb_random_burst_test#vip@tb_top@+VIP_SLAVE_ACTIVE' ahb_multi_slave_test@tb_ahb_multi \
              ahb_reset_test@tb_top@+VIP_RESET_AT=2003 ;;
    ahb_w128) echo 'ahb_multi_slave_test#w128' ;;
    axi) echo axi_random_test axi_random_top_test 'axi_random_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' \
              'axi_random_top_test#vip@work.tb_vip@+VIP_SLAVE_ACTIVE' axi_vip_outstanding_test@work.tb_vip \
              axi_vip_reset_test@work.tb_vip@+VIP_RESET_AT=2003 ;;
    axi_w128) echo 'axi_random_test#w128@work_w128.tb_vip@+VIP_SLAVE_ACTIVE' 'axi_random_top_test#w128@work_w128.tb_vip@+VIP_SLAVE_ACTIVE' ;;
    amba) echo ;;
  esac
}

pass=0; fail=0
run_one() {   # suite spec seed logname
  local s="$1" spec="$2" seed="$3" lname="$4"
  local test="${spec%%[#@]*}" rest top extra=""
  rest="${spec#*@}"; [ "$rest" = "$spec" ] && rest=""
  top="${rest%%@*}"; [ -z "$top" ] && top="$(suite_top "$s")"
  [ "$rest" != "${rest#*@}" ] && extra="${rest#*@}"
  local log="$OUT/$s/$lname.log"
  vsim -c -coverage -sv_seed "$seed" -do "coverage save -onexit ucdb/$lname.ucdb; run -all; quit -f" \
       "$top" "+UVM_TESTNAME=$test" $extra > "$log" 2>&1
  local e f
  e="$(grep -oE 'UVM_ERROR *: *[0-9]+' "$log" | tail -1 | grep -oE '[0-9]+$')"
  f="$(grep -oE 'UVM_FATAL *: *[0-9]+' "$log" | tail -1 | grep -oE '[0-9]+$')"
  if [ "${e:-x}" = 0 ] && [ "${f:-x}" = 0 ]; then pass=$((pass+1)); r=PASS; else fail=$((fail+1)); r=FAIL; fi
  printf '%-5s %-9s %-50s seed=%s\n' "$r" "$s" "$lname" "$seed" | tee -a "$OUT/summary_sh.txt"
}

for s in $SUITES; do
  dir="$ROOT/$(suite_dir "$s")"
  mkdir -p "$OUT/$s" "$dir/ucdb"
  ( cd "$dir" && suite_compile "$s" ) > "$OUT/$s/compile_sh.log" 2>&1 || { echo "COMPILE FAILED: $s (see $OUT/$s/compile_sh.log)"; fail=$((fail+1)); continue; }
  cd "$dir"
  for spec in $(suite_tests "$s"); do
    lname="$(echo "${spec%%@*}" | tr '#' '_')"
    run_one "$s" "$spec" "$BASE_SEED" "$lname"
  done
  for spec in $(suite_rand "$s"); do
    base="$(echo "${spec%%@*}" | tr '#' '_')"
    for seed in $SEEDS; do
      [ "$seed" = "$BASE_SEED" ] && lname="$base" || lname="${base}_s$seed"
      run_one "$s" "$spec" "$seed" "$lname"
    done
  done
  cd "$ROOT"
done
echo "TOTAL pass=$pass fail=$fail" | tee -a "$OUT/summary_sh.txt"
[ "$fail" = 0 ]
