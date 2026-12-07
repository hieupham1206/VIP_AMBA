@echo off
setlocal enabledelayedexpansion

REM  ahb_feedthrough cua Lattice Radiant - kiem chung tren QuestaSim

echo ============================================================
echo   RUNNING LATTICE AHB_FEEDTHROUGH VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AHB_DIR=..\..\..\ahb
set RTL_DIR=..\rtl

echo.
echo [1/3] Compiling AHB VIP + Lattice ahb_feedthrough DUT ...

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_if failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_pkg failed & exit /b 1)

vlog -timescale 1ns/1ps -cover bcesfx -work work %RTL_DIR%\ahb_feedthrough.v
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_feedthrough RTL failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv +incdir+%AHB_DIR%\tests +incdir+. tb_top.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] Testbench compilation failed & exit /b 1)

echo [OK] All compilations successful

set RUN_TEST=%1
if "%RUN_TEST%"=="" (
    set TESTS=lattice_ahb_feed_basic_test lattice_ahb_feed_sequential_test lattice_ahb_feed_random_test ahb_addr_sweep_test ahb_rand_test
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
    vsim +UVM_TESTNAME=%%T -coverage -c -voptargs="+acc" tb_top -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs/%%T.log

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
echo [3/3] Generating Coverage Report...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\lattice_ahb_feed_merged.ucdb !UCDB_FILES!
vcover report -code bcesf -totals ucdb\lattice_ahb_feed_merged.ucdb
vcover report -code bcesf -bydu ucdb\lattice_ahb_feed_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\lattice_ahb_feed_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\lattice_ahb_feed_merged.ucdb

echo.
echo ============================================================
echo   LATTICE AHB_FEEDTHROUGH REGRESSION SUMMARY
echo ============================================================
echo   Passed: %PASS_COUNT%
echo   Failed: %FAIL_COUNT%
echo   Coverage Report: covhtmlreport\index.html
echo ============================================================

if %FAIL_COUNT% gtr 0 (exit /b 1) else (exit /b 0)
