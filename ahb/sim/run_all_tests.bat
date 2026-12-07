@echo off
REM Script regression cho VIP AHB
REM Chay tat ca test AHB, merge coverage, xuat report HTML

setlocal enabledelayedexpansion

set PASS_COUNT=0
set FAIL_COUNT=0

vlib work
vmap work work

echo ============================================================
echo  Compiling AHB VIP...
echo ============================================================
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_if.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_pkg.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ../rtl/ahb_slave_buggy.sv ../rtl/ahb_slave_mem.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_top.sv

if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

REM Danh sach test
set TESTS=ahb_sanity_test ahb_single_rw_test ahb_buggy_slave_test ahb_wrap_1kb_test ahb_active_slave_test ahb_err_inj_test ahb_active_slave_wait_test ahb_rtl_error_test

for %%T in (%TESTS%) do (
    echo.
    echo ============================================================
    echo  Running: %%T
    echo ============================================================
    if not exist logs mkdir logs
    vsim -c -coverage -voptargs="+cover=bcesfx +acc" tb_top +UVM_TESTNAME=%%T -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs/%%T.log
    
    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul && findstr /C:"UVM_FATAL :    0" logs\%%T.log >nul
    if !ERRORLEVEL! EQU 0 (
        set /a PASS_COUNT+=1
        echo  [PASS] %%T
    ) else (
        set /a FAIL_COUNT+=1
        echo  [FAIL] %%T
    )
)

echo.
echo ============================================================
echo  Merging Coverage...
echo ============================================================
vcover merge ucdb/merged.ucdb ucdb/ahb_sanity_test.ucdb ucdb/ahb_single_rw_test.ucdb ucdb/ahb_buggy_slave_test.ucdb ucdb/ahb_wrap_1kb_test.ucdb ucdb/ahb_active_slave_test.ucdb ucdb/ahb_err_inj_test.ucdb ucdb/ahb_active_slave_wait_test.ucdb ucdb/ahb_rtl_error_test.ucdb

echo.
echo ============================================================
echo  Generating HTML Coverage Report...
echo ============================================================
vcover report -html -htmldir covhtmlreport ucdb/merged.ucdb

echo.
echo ============================================================
echo  REGRESSION SUMMARY
echo ============================================================
echo  Passed: %PASS_COUNT%
echo  Failed: %FAIL_COUNT%
echo  Report: covhtmlreport\index.html
echo ============================================================

endlocal
