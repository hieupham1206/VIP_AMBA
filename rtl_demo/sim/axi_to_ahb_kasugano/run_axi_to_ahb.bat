@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung bridge AXI sang AHB cua Kasugano

echo ============================================================
echo   RUNNING AXI-TO-AHB BRIDGE (Kasugano) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AXI_DIR=..\..\..\axi
set AHB_DIR=..\..\..\ahb
set BRIDGE_DIR=..\..\axi_to_ahb_kasugano

echo.
echo [1/3] Compiling AXI VIP (No Coverage) + AXI2AHB RTL (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work +define+AXI_IF_DATA_WIDTH=64 +define+AXI_MAX_DATA_WIDTH=64 +define+AHB_IF_DATA_WIDTH=64 ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  %AXI_DIR%\sv\axi_if.sv ^
  %AXI_DIR%\sv\axi_pkg.sv ^
  +incdir+%AHB_DIR%\sv ^
  +incdir+%AHB_DIR%\sv\env ^
  +incdir+%AHB_DIR%\sv\seq_lib ^
  +incdir+%AHB_DIR%\tests ^
  %AHB_DIR%\sv\ahb_if.sv ^
  %AHB_DIR%\sv\ahb_pkg.sv ^
  -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] VIP compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ^
  +incdir+%BRIDGE_DIR% ^
  %BRIDGE_DIR%\fifo_wrapper.v ^
  %BRIDGE_DIR%\addr_fifo.v ^
  %BRIDGE_DIR%\data_fifo.v ^
  %BRIDGE_DIR%\id_send_fifo.v ^
  %BRIDGE_DIR%\size_fifo.v ^
  %BRIDGE_DIR%\write_fifo.v ^
  %BRIDGE_DIR%\rdata_fifo.v ^
  %BRIDGE_DIR%\resp_fifo.v ^
  %BRIDGE_DIR%\id_resp_fifo.v ^
  %BRIDGE_DIR%\axi2fifo.v ^
  %BRIDGE_DIR%\fifo2axi.v ^
  %BRIDGE_DIR%\axi_controller.v ^
  %BRIDGE_DIR%\ahb_controller.v ^
  %BRIDGE_DIR%\axi2ahb_bridge_top.v ^
  -l logs\compile_rtl.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] RTL compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work +define+AXI_IF_DATA_WIDTH=64 +define+AXI_MAX_DATA_WIDTH=64 +define+AHB_IF_DATA_WIDTH=64 ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  +incdir+%AHB_DIR%\sv ^
  +incdir+%AHB_DIR%\sv\master ^
  +incdir+%AHB_DIR%\sv\slave ^
  +incdir+%AHB_DIR%\sv\env ^
  +incdir+%AHB_DIR%\sv\seq_lib ^
  +incdir+%AHB_DIR%\tests ^
  +incdir+.\tests ^
  +incdir+%BRIDGE_DIR% ^
  tb_axi_to_ahb.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 4 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=axi_to_ahb_basic_test axi_to_ahb_stress_test axi_to_ahb_random_test axi_to_ahb_burst_test axi_to_ahb_seq_burst_test axi_to_ahb_outstanding_test axi_to_ahb_wait_state_test axi_to_ahb_w_before_aw_test axi_to_ahb_wr_rd_overlap_test axi_to_ahb_unaligned_test axi_to_ahb_fixed_burst_test axi_to_ahb_concurrent_wr_burst_test axi_to_ahb_burst_wait_test axi_to_ahb_wvalid_gap_test
) else (
    set TESTS=%RUN_TEST%
)

echo.
echo [2/3] Executing Test Suite...
set FAIL_COUNT=0
set PASS_COUNT=0

for %%T in (%TESTS%) do (
    echo.
    echo ------------------------------------------------------------
    echo  Running %%T ...
    echo ------------------------------------------------------------
    vsim -c -coverage -voptargs="+acc" tb_axi_to_ahb +UVM_TESTNAME=%%T +UVM_VERBOSITY=UVM_HIGH ^
      -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" ^
      -l logs\%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%T PASSED
        set /a PASS_COUNT+=1
    ) else (
        echo [FAIL] %%T FAILED - Check logs\%%T.log
        set /a FAIL_COUNT+=1
    )
)

echo.
echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\axi_to_ahb_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\axi_to_ahb_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\axi_to_ahb_merged.ucdb
vcover report -code bcesf -bydu ucdb\axi_to_ahb_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\axi_to_ahb_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\axi_to_ahb_merged.ucdb

echo.
echo ============================================================
echo   AXI2AHB BRIDGE REGRESSION SUMMARY
echo ============================================================
echo   Passed: %PASS_COUNT%
echo   Failed: %FAIL_COUNT%
echo   Coverage Report: covhtmlreport\index.html
echo ============================================================

if %FAIL_COUNT% gtr 0 (
    exit /b 1
) else (
    exit /b 0
)
