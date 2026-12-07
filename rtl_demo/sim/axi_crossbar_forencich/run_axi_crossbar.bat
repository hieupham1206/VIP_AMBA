@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung AXI crossbar cua Alex Forencich

echo ============================================================
echo   RUNNING 2x2 AXI CROSSBAR (Alex Forencich) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AXI_DIR=..\..\..\axi
set CROSSBAR_DIR=..\..\axi_crossbar_forencich
set RAM_DIR=..\..\axi_ram_forencich

echo.
echo [1/3] Compiling AXI VIP (No Coverage) + Crossbar RTL (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  %AXI_DIR%\sv\axi_if.sv ^
  %AXI_DIR%\sv\axi_pkg.sv ^
  -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] VIP compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ^
  %RAM_DIR%\axi_ram.v ^
  %CROSSBAR_DIR%\priority_encoder.v ^
  %CROSSBAR_DIR%\arbiter.v ^
  %CROSSBAR_DIR%\axi_register_wr.v ^
  %CROSSBAR_DIR%\axi_register_rd.v ^
  %CROSSBAR_DIR%\axi_register.v ^
  %CROSSBAR_DIR%\axi_crossbar_addr.v ^
  %CROSSBAR_DIR%\axi_crossbar_rd.v ^
  %CROSSBAR_DIR%\axi_crossbar_wr.v ^
  %CROSSBAR_DIR%\axi_crossbar.v ^
  -l logs\compile_rtl.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] RTL compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  +incdir+.\tests ^
  tb_axi_crossbar.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 3 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=axi_crossbar_basic_test axi_crossbar_cross_traffic_test axi_crossbar_concurrent_test axi_crossbar_decerr_test axi_crossbar_decerr_burst_write_test axi_crossbar_decerr_lockup_test axi_crossbar_burst_stress_test axi_crossbar_vip_rand_test axi_crossbar_vip_stress_test axi_crossbar_interleave_test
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
    vsim -c -coverage -voptargs="+acc" tb_axi_crossbar +UVM_TESTNAME=%%T ^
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
vcover merge ucdb\axi_crossbar_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\axi_crossbar_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\axi_crossbar_merged.ucdb
vcover report -code bcesf -bydu ucdb\axi_crossbar_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\axi_crossbar_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\axi_crossbar_merged.ucdb

echo.
echo ============================================================
echo   AXI CROSSBAR REGRESSION SUMMARY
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
