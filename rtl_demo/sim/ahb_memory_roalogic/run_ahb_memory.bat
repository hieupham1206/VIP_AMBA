@echo off
setlocal enabledelayedexpansion
set AHB_DIR=..\..\..\ahb
set RTL_DIR=..\..\ahb_memory_roalogic
set SRAM_DIR=..\..\ahb_sram_roalogic
set WORK_DIR=work

if not exist %WORK_DIR% vlib %WORK_DIR%
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo [1/3] Compiling AHB VIP (No Coverage) + RoaLogic AHB Memory Subsystem (RTL Coverage)...
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_if.sv -l logs\compile_if.log
if %errorlevel% neq 0 exit /b 1
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\sv %AHB_DIR%\sv\ahb_pkg.sv -l logs\compile_ahb.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -cover bcesfx -work %WORK_DIR% %RTL_DIR%\ahb3lite_pkg.sv %SRAM_DIR%\rl_ram_1r1w.sv %RTL_DIR%\ahb3lite_sram1rw.sv -l logs\compile_rtl.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -work %WORK_DIR% +incdir+%AHB_DIR%\tests +incdir+%AHB_DIR%\sv +incdir+.\tests tb_ahb_memory.sv -l logs\compile_tb.log
if %errorlevel% neq 0 exit /b 1

echo [2/3] Running RoaLogic AHB Memory Tests...
set TESTS=ahb_memory_basic_test ahb_memory_sizes_test ahb_memory_burst_test ahb_memory_rand_xfer_test ahb_memory_incr_offset_test ahb_memory_wrap_size_test ahb_memory_busy_test ahb_memory_vip_rand_test ahb_memory_vip_stress_test
for %%T in (%TESTS%) do (
  echo   - Running %%T...
  vsim -c -coverage -voptargs="+acc" %WORK_DIR%.tb_ahb_memory +UVM_TESTNAME=%%T ^
    -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log
  if !errorlevel! neq 0 exit /b 1
)

echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\ahb_memory_merged.ucdb !UCDB_FILES!
if exist cov_exclude.do (
    vsim -c -viewcov ucdb\ahb_memory_merged.ucdb -do "do cov_exclude.do; coverage report -code bcesf -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log >nul
)

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\ahb_memory_merged.ucdb
vcover report -code bcesf -bydu ucdb\ahb_memory_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\ahb_memory_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\ahb_memory_merged.ucdb
echo [PASS] ahb_memory Suite Completed Successfully
exit /b 0
