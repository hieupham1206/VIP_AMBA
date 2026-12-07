@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung bat loi cho slave AHB-Lite cua Yadav

echo ============================================================
echo   RUNNING YADAV AHB-LITE SLAVE BUG HUNTER VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AHB_DIR=..\..\..\ahb
set RTL_DIR=..\..\E_ahb_slave_yadav

echo.
echo [1/3] Compiling AHB VIP (No Coverage) + AHB_Lite_Slave (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv -l logs\compile_if.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb_if compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] ahb_pkg compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work %RTL_DIR%\AHB_Lite_Slave.v -l logs\compile_slave.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] AHB_Lite_Slave compile failed! & exit /b 1 )

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\tests +incdir+%AHB_DIR%\sv +incdir+.\tests tb_ahb_slave_yadav.sv -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] tb_ahb_slave_yadav compile failed! & exit /b 1 )

echo [OK] All compilations successful!

REM Chay test duoc chi dinh hoac ca 3 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=ahb_slave_yadav_phase_bug_test ahb_slave_yadav_pipeline_crosstalk_test ahb_slave_yadav_regmap_test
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
    vsim -c -coverage -voptargs="+acc" tb_ahb_slave_yadav +UVM_TESTNAME=%%T ^
      -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" ^
      -l logs\%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul && findstr /C:"UVM_FATAL :    0" logs\%%T.log >nul
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%T PASSED - all expected bugs detected, no unexpected errors - see BUG DETECTED lines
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
vcover merge ucdb\ahb_slave_yadav_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_slave_yadav_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_slave_yadav_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_slave_yadav_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_slave_yadav_merged.ucdb
echo [DONE] Yadav AHB-Lite Slave Verification Completed.
exit /b 0
