@echo off
setlocal enabledelayedexpansion
set AHB_DIR=..\..\..\ahb
set APB_DIR=..\..\..\apb
set BRIDGE_DIR=..\..\ahb_to_apb_roalogic
set GPIO_DIR=..\..\apb_gpio_roalogic
set WORK_DIR=work

if not exist %WORK_DIR% vlib %WORK_DIR%
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo [1/3] Compiling AHB and APB VIP (No Coverage) + RoaLogic Bridge + GPIO (RTL Coverage)...
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv -l logs\compile_if.log
if %errorlevel% neq 0 exit /b 1
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv -l logs\compile_ahb.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -cover bcesfx -work %WORK_DIR% %BRIDGE_DIR%\ahb3lite_pkg.sv %BRIDGE_DIR%\ahb3lite_apb_bridge.sv %GPIO_DIR%\apb_gpio.sv -l logs\compile_rtl.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\tests +incdir+%AHB_DIR%\sv +incdir+.\tests tb_ahb_to_apb_roalogic.sv -l logs\compile_tb.log
if %errorlevel% neq 0 exit /b 1

echo [2/3] Running RoaLogic AHB to APB Bridge Tests...
set TESTS=ahb_to_apb_roalogic_basic_test ahb_to_apb_roalogic_burst_test ahb_to_apb_roalogic_stress_test ahb_to_apb_roalogic_burst_busy_test ahb_to_apb_roalogic_subword_lane_test
for %%T in (%TESTS%) do (
  echo   - Running %%T...
  vsim -c -coverage -voptargs="+acc" %WORK_DIR%.tb_ahb_to_apb_roalogic +UVM_TESTNAME=%%T ^
    -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log
  if !errorlevel! neq 0 exit /b 1
)

echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\ahb_to_apb_roalogic_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\ahb_to_apb_roalogic_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_to_apb_roalogic_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_to_apb_roalogic_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_to_apb_roalogic_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_to_apb_roalogic_merged.ucdb
echo [PASS] ahb_to_apb_roalogic Suite Completed Successfully
exit /b 0
