@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung RAM AXI4 cua Alex Forencich

echo ============================================================
echo   RUNNING AXI4 RAM (Alex Forencich Open-Source RTL) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AXI_DIR=..\..\..\axi
set RTL_DIR=..\..\axi_ram_forencich

echo.
echo [1/3] Compiling AXI VIP (No Coverage) + Alex Forencich axi_ram.v (RTL Coverage) ...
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
  %RTL_DIR%\axi_ram.v ^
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
  tb_axi_ram.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 5 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=axi_ram_basic_test axi_ram_burst_test axi_ram_wstrb_test axi_ram_pipelined_stress_test axi_ram_random_test axi_ram_stress_test axi_ram_wrap_test axi_ram_vip_rand_test
) else (
    set TESTS=%RUN_TEST%
)

echo.
echo [2/3] Executing Test Suite...
for %%T in (%TESTS%) do (
    echo.
    echo ------------------------------------------------------------
    echo  Running %%T ...
    echo ------------------------------------------------------------
    vsim -c -coverage -voptargs="+acc" tb_axi_ram +UVM_TESTNAME=%%T ^
      -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" ^
      -l logs\%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%T PASSED
    ) else (
        echo [FAIL] %%T FAILED - Check logs\%%T.log
    )
)

echo.
echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\axi_ram_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\axi_ram_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\axi_ram_merged.ucdb
vcover report -code bcesf -bydu ucdb\axi_ram_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\axi_ram_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\axi_ram_merged.ucdb
echo [DONE] AXI4 RAM Verification Completed.
exit /b 0
