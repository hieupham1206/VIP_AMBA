@echo off
setlocal enabledelayedexpansion

REM  apb_feed (APB feedthrough) cua Lattice Radiant - QuestaSim

echo ============================================================
echo   RUNNING LATTICE APB_FEED (FEEDTHROUGH) VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set APB_DIR=..\..\..\apb
set RTL_DIR=..\rtl

echo.
echo [1/3] Compiling APB VIP + Lattice apb_feed DUT ...

vlog -sv -mfcu +acc ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv\coverage ^
  +incdir+%APB_DIR%\sv\scoreboard ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\tests ^
  +define+UVM_NO_DPI ^
  -L work ^
  %APB_DIR%\sv\apb_pkg.sv ^
  -l logs\compile_vip.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] APB VIP compilation failed! & exit /b 1 )

vlog -mfcu +acc -cover bcesfx -L work ^
  %RTL_DIR%\apb_feed.v ^
  -l logs\compile_rtl.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] RTL compilation failed! & exit /b 1 )

vlog -sv -mfcu +acc ^
  +incdir+%APB_DIR%\sv ^
  +incdir+%APB_DIR%\sv\master ^
  +incdir+%APB_DIR%\sv\slave ^
  +incdir+%APB_DIR%\sv\seq_lib ^
  +incdir+%APB_DIR%\sv\checks ^
  +incdir+%APB_DIR%\sv\coverage ^
  +incdir+%APB_DIR%\sv\scoreboard ^
  +incdir+%APB_DIR%\sv\env ^
  +incdir+%APB_DIR%\tests ^
  +define+UVM_NO_DPI ^
  -L work ^
  tb_top.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

set RUN_TEST=%1
if "%RUN_TEST%"=="" (
    set TESTS=lattice_apb_feed_basic_test lattice_apb_feed_burst_test lattice_apb_feed_random_test apb_addr_sweep_test apb_back2back_test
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
    vsim -c -coverage -voptargs="+acc" tb_top +UVM_TESTNAME=%%T ^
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
echo [3/3] Generating Coverage Report...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\lattice_apb_feed_merged.ucdb !UCDB_FILES!
vcover report -code bcesf -totals ucdb\lattice_apb_feed_merged.ucdb
vcover report -code bcesf -bydu ucdb\lattice_apb_feed_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\lattice_apb_feed_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\lattice_apb_feed_merged.ucdb

echo.
echo ============================================================
echo   LATTICE APB_FEED REGRESSION SUMMARY
echo ============================================================
echo   Passed: %PASS_COUNT%
echo   Failed: %FAIL_COUNT%
echo   Coverage Report: covhtmlreport\index.html
echo ============================================================

if %FAIL_COUNT% gtr 0 (exit /b 1) else (exit /b 0)
