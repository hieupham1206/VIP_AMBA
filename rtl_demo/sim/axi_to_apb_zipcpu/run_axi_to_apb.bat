@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung bridge axil2apb cua ZipCPU

echo ============================================================
echo   RUNNING AXI-TO-APB BRIDGE (ZipCPU axil2apb) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AXI_DIR=..\..\..\axi
set AHB_DIR=..\..\..\ahb
set APB_DIR=..\..\..\apb
set AMBA_DIR=..\..\..\amba
set BRIDGE_DIR=..\..\axi_to_apb_zipcpu
set GPIO_DIR=..\..\apb_gpio_roalogic

echo.
echo [1/3] Compiling AXI VIP (No Coverage) + axil2apb (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  +incdir+%AXI_DIR%\sv\checks ^
  +incdir+%AHB_DIR%\sv ^
  +incdir+%AHB_DIR%\sv\master ^
  +incdir+%AHB_DIR%\sv\slave ^
  +incdir+%AHB_DIR%\sv\seq_lib ^
  +incdir+%AHB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%AMBA_DIR%\sv ^
  %AXI_DIR%\sv\axi_if.sv ^
  %AXI_DIR%\sv\axi_pkg.sv ^
  %AHB_DIR%\sv\ahb_if.sv ^
  %AHB_DIR%\sv\ahb_pkg.sv ^
  %APB_DIR%\sv\apb_if.sv ^
  %APB_DIR%\sv\apb_pkg.sv ^
  %AMBA_DIR%\amba_pkg.sv ^
  -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] VIP compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ^
  %BRIDGE_DIR%\skidbuffer.v ^
  %BRIDGE_DIR%\axil2apb.v ^
  %GPIO_DIR%\apb_gpio.sv ^
  -l logs\compile_rtl.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] RTL compilation failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  +incdir+%AXI_DIR%\sv\checks ^
  +incdir+%AHB_DIR%\sv ^
  +incdir+%AHB_DIR%\sv\master ^
  +incdir+%AHB_DIR%\sv\slave ^
  +incdir+%AHB_DIR%\sv\seq_lib ^
  +incdir+%AHB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%AMBA_DIR%\sv ^
  +incdir+.\tests ^
  tb_axi_to_apb.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 3 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=axi_to_apb_basic_test axi_to_apb_stress_test axi_to_apb_random_test axi_to_apb_pipelined_test axi_to_apb_first_rw_test axi_to_apb_sys_test axi_to_apb_pstrb_read_test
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
    vsim -c -coverage -voptargs="+acc" tb_axi_to_apb +UVM_TESTNAME=%%T ^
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
vcover merge ucdb\axi_to_apb_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\axi_to_apb_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\axi_to_apb_merged.ucdb
vcover report -code bcesf -bydu ucdb\axi_to_apb_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\axi_to_apb_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\axi_to_apb_merged.ucdb

echo.
echo ============================================================
echo   AXI-TO-APB BRIDGE REGRESSION SUMMARY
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
