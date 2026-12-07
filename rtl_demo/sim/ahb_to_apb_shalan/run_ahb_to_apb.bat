@echo off
setlocal enabledelayedexpansion

REM  Script chay test bridge AHB sang APB bang QuestaSim

echo ============================================================
echo   RUNNING AHB TO APB BRIDGE (Mohamed Shalan) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo.
echo [1/3] Compiling AHB + APB VIP (No Coverage) + AHB_APB_BRIDGE (RTL Coverage) ...
vlog -sv -timescale 1ns/1ps -work work +incdir+../../../ahb/sv ../../../ahb/sv/ahb_if.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_if failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+../../../ahb/sv ../../../ahb/sv/ahb_pkg.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_pkg failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+../../../apb/sv ../../../apb/sv/apb_if.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] apb_if failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+../../../apb/sv ../../../apb/sv/apb_pkg.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] apb_pkg failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../../ahb_to_apb_shalan +incdir+../../ahb_to_apb_shalan/include ../../ahb_to_apb_shalan/AHB_APB_BRIDGE.v
if %ERRORLEVEL% NEQ 0 (echo [ERROR] AHB_APB_BRIDGE compilation failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ../../apb_gpio_roalogic/apb_gpio.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] apb_gpio compilation failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+../../../ahb/sv +incdir+../../../ahb/tests +incdir+../../../apb/sv +incdir+. tb_ahb_to_apb.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] Testbench compilation failed & exit /b 1)

echo [OK] All compilations successful

REM Chay test duoc chi dinh hoac ca 4 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=ahb_to_apb_basic_test ahb_to_apb_pipelined_test ahb_to_apb_random_test ahb_to_apb_ready_idle_test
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
    vsim +UVM_TESTNAME=%%T -coverage -c -voptargs="+acc" tb_ahb_to_apb -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs/%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul
    if !ERRORLEVEL! equ 0 (
        echo [PASS] %%T PASSED
        set /a PASS_COUNT+=1
    ) else (
        echo [FAIL] %%T FAILED - Check logs/%%T.log
        set /a FAIL_COUNT+=1
    )
)

echo.
echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\ahb_to_apb_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\ahb_to_apb_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_to_apb_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_to_apb_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_to_apb_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_to_apb_merged.ucdb

echo.
echo ============================================================
echo   AHB TO APB BRIDGE REGRESSION SUMMARY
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
