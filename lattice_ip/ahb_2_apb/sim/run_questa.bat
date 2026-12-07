@echo off
setlocal enabledelayedexpansion
if defined QUESTA_HOME set "PATH=%QUESTA_HOME%\win64;%PATH%"

REM  Bridge ahb_2_apb cua Lattice Radiant - kiem chung tren QuestaSim

echo ============================================================
echo   RUNNING LATTICE AHB_2_APB BRIDGE VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set AHB_DIR=..\..\..\ahb
set APB_DIR=..\..\..\apb
set RTL_DIR=..\rtl

echo.
echo [1/3] Compiling AHB VIP + Lattice ahb_2_apb DUT ...

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_if failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_pkg failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%APB_DIR%\sv %APB_DIR%\sv\apb_if.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] apb_if failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%APB_DIR%\sv %APB_DIR%\sv\apb_pkg.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] apb_pkg failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -cover bcesfx -work work %RTL_DIR%\ahb_2_apb.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb_2_apb RTL compilation failed & exit /b 1)

vlog -sv -timescale 1ns/1ps -work work +incdir+%AHB_DIR%\sv +incdir+%AHB_DIR%\tests +incdir+%APB_DIR%\sv +incdir+. tb_top.sv
if %ERRORLEVEL% NEQ 0 (echo [ERROR] Testbench compilation failed & exit /b 1)

echo [OK] All compilations successful

REM Chay test duoc chi dinh hoac chay tat ca
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=lattice_ahb2apb_basic_test lattice_ahb2apb_pipelined_test lattice_ahb2apb_random_test lattice_ahb2apb_stress_test lattice_ahb2apb_error_resp_test lattice_ahb2apb_addr_sweep_test lattice_ahb2apb_subword_test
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
vcover merge ucdb\lattice_ahb2apb_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\lattice_ahb2apb_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\lattice_ahb2apb_merged.ucdb
vcover report -code bcesf -bydu ucdb\lattice_ahb2apb_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\lattice_ahb2apb_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\lattice_ahb2apb_merged.ucdb

echo.
echo ============================================================
echo   LATTICE AHB_2_APB REGRESSION SUMMARY
echo ============================================================
echo   Passed: %PASS_COUNT%
echo   Failed: %FAIL_COUNT%
echo   Coverage Report: covhtmlreport\index.html
echo ============================================================

if %FAIL_COUNT% gtr 0 (exit /b 1) else (exit /b 0)
