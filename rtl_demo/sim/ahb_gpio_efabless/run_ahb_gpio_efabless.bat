@echo off
setlocal enabledelayedexpansion
set AHB_DIR=..\..\..\ahb
set RTL_DIR=..\..\ahb_gpio_efabless
set WORK_DIR=work

if not exist %WORK_DIR% vlib %WORK_DIR%
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo [1/3] Compiling AHB VIP (No Coverage) + Efabless AHB GPIO (RTL Coverage)...
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv -l logs\compile_if.log
if %errorlevel% neq 0 exit /b 1
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv -l logs\compile_ahb.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -cover bcesfx -work %WORK_DIR% %RTL_DIR%\ef_util_gating_cell.v %RTL_DIR%\EF_GPIO8.v %RTL_DIR%\EF_GPIO8_ahbl.v -l logs\compile_rtl.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\tests +incdir+%AHB_DIR%\sv +incdir+.\tests tb_ahb_gpio_efabless.sv -l logs\compile_tb.log
if %errorlevel% neq 0 exit /b 1

echo [2/3] Running Efabless AHB GPIO Tests...
set TESTS=ahb_gpio_efabless_basic_test ahb_gpio_efabless_dir_test ahb_gpio_efabless_irq_test
for %%T in (%TESTS%) do (
  echo   - Running %%T...
  vsim -c -coverage -voptargs="+acc" %WORK_DIR%.tb_ahb_gpio_efabless +UVM_TESTNAME=%%T ^
    -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log
  if !errorlevel! neq 0 exit /b 1
)

echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\ahb_gpio_efabless_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_gpio_efabless_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_gpio_efabless_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_gpio_efabless_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_gpio_efabless_merged.ucdb
echo [PASS] ahb_gpio_efabless Suite Completed Successfully
exit /b 0
