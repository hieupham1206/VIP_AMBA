@echo off
setlocal enabledelayedexpansion

REM  Script chay kiem chung bat loi cho slave APB cua Dutt

echo ============================================================
echo   RUNNING DUTT APB SLAVE BUG HUNTER VERIFICATION
echo ============================================================

if not exist work vlib work
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

set APB_DIR=..\..\..\apb
set RTL_DIR=..\..\E_apb_slave_dutt

echo.
echo [1/3] Compiling APB VIP (No Coverage) + apb_slave.v (RTL Coverage) ...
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
if %ERRORLEVEL% neq 0 ( echo [ERROR] VIP compilation failed! & exit /b 1 )

vlog -sv -mfcu +acc -cover bcesfx -L work ^
  %RTL_DIR%\apb_slave.v ^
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
  +incdir+.\tests ^
  +incdir+%RTL_DIR% ^
  +define+UVM_NO_DPI ^
  -L work ^
  tb_apb_slave_dutt.sv ^
  -l logs\compile_tb.log
if %ERRORLEVEL% neq 0 ( echo [ERROR] TB compilation failed! & exit /b 1 )
echo [OK] Compilation successful!

REM Chay test duoc chi dinh hoac ca 3 test
set RUN_TEST=%1

if "%RUN_TEST%"=="" (
    set TESTS=apb_slave_dutt_valid_test apb_slave_dutt_invalid_addr_test apb_slave_dutt_boundary_test apb_slave_dutt_protocol_error_test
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
    vsim -c -coverage -voptargs="+acc" tb_apb_slave_dutt +UVM_TESTNAME=%%T ^
      -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" ^
      -l logs\%%T.log

    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul && findstr /C:"UVM_FATAL :    0" logs\%%T.log >nul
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
vcover merge ucdb\apb_slave_dutt_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\apb_slave_dutt_merged.ucdb
vcover report -code bcesf -bydu ucdb\apb_slave_dutt_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\apb_slave_dutt_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\apb_slave_dutt_merged.ucdb
echo [DONE] Dutt APB Slave Verification Completed.
exit /b 0
