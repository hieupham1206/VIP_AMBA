@echo off
setlocal enabledelayedexpansion
set APB_DIR=..\..\..\apb
set RTL_DIR=..\..\apb_timer_efabless
set WORK_DIR=work

if not exist %WORK_DIR% vlib %WORK_DIR%
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo [1/3] Compiling APB VIP (No Coverage) + Efabless APB Timer (RTL Coverage)...
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% ^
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
  %APB_DIR%\sv\apb_pkg.sv -l logs\compile_vip.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -cover bcesfx -work %WORK_DIR% ^
  %RTL_DIR%\EF_TCC32.v ^
  %RTL_DIR%\EF_TCC32_apb.v -l logs\compile_rtl.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -work %WORK_DIR% ^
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
  +define+UVM_NO_DPI ^
  tb_apb_timer_efabless.sv -l logs\compile_tb.log
if %errorlevel% neq 0 exit /b 1

echo [2/3] Running Efabless APB Timer Tests...
set TESTS=apb_timer_efabless_basic_test apb_timer_efabless_compare_test apb_timer_efabless_irq_test
for %%T in (%TESTS%) do (
  echo   - Running %%T...
  vsim -c -coverage -voptargs="+acc" %WORK_DIR%.tb_apb_timer_efabless +UVM_TESTNAME=%%T ^
    -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log
  if !errorlevel! neq 0 exit /b 1
)

echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\apb_timer_efabless_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\apb_timer_efabless_merged.ucdb
vcover report -code bcesf -bydu ucdb\apb_timer_efabless_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\apb_timer_efabless_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\apb_timer_efabless_merged.ucdb
echo [PASS] apb_timer_efabless Suite Completed Successfully
exit /b 0
