@echo off
setlocal enabledelayedexpansion
if not defined QUESTA_HOME for %%i in (vsim.exe) do set "QUESTA_HOME=%%~dp$PATH:i.."
set AXI_DIR=..\..\..\axi
set RTL_DIR=..\..\axi_fifo_forencich
set RAM_DIR=..\..\axi_ram_forencich
set WORK_DIR=work

if not exist %WORK_DIR% vlib %WORK_DIR%
if not exist logs mkdir logs
if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

echo [1/3] Compiling AXI VIP (No Coverage) + axi_fifo (RTL Coverage)...
vlog -sv -timescale 1ns/1ps -work %WORK_DIR% ^
  +define+UVM_NO_DPI ^
  +incdir+%QUESTA_HOME%\verilog_src\uvm-1.1d\src ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  %AXI_DIR%\sv\axi_if.sv ^
  %AXI_DIR%\sv\axi_pkg.sv -l logs\compile_vip.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -cover bcesfx -work %WORK_DIR% ^
  %RTL_DIR%\axi_fifo_rd.v ^
  %RTL_DIR%\axi_fifo_wr.v ^
  %RTL_DIR%\axi_fifo.v ^
  %RAM_DIR%\axi_ram.v -l logs\compile_rtl.log
if %errorlevel% neq 0 exit /b 1

vlog -sv -timescale 1ns/1ps -work %WORK_DIR% ^
  +define+UVM_NO_DPI ^
  +incdir+%QUESTA_HOME%\verilog_src\uvm-1.1d\src ^
  +incdir+%AXI_DIR%\sv ^
  +incdir+%AXI_DIR%\sv\master ^
  +incdir+%AXI_DIR%\sv\slave ^
  +incdir+%AXI_DIR%\sv\env ^
  +incdir+%AXI_DIR%\sv\seq_lib ^
  +incdir+%AXI_DIR%\tests ^
  +incdir+.\tests ^
  tb_axi_fifo.sv -l logs\compile_tb.log
if %errorlevel% neq 0 exit /b 1

echo [2/3] Running axi_fifo Tests...
set TESTS=axi_fifo_basic_test axi_fifo_burst_test axi_fifo_stress_test axi_fifo_burst_stress_test axi_fifo_full_test axi_fifo_vip_rand_test
for %%T in (%TESTS%) do (
  echo   - Running %%T...
  vsim -c -coverage -sv_lib %QUESTA_HOME%/uvm-1.1d/win64/uvm_dpi -voptargs="+acc" %WORK_DIR%.tb_axi_fifo +UVM_TESTNAME=%%T ^
    -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log
  if !errorlevel! neq 0 exit /b 1
)

echo [3/3] Generating Coverage Report (RTL DUT Only)...
set UCDB_FILES=
for %%T in (%TESTS%) do (
    if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
)
vcover merge ucdb\axi_fifo_merged.ucdb !UCDB_FILES!

echo.
echo ============================================================
echo   RTL HARDWARE CODE COVERAGE SUMMARY (DUT ONLY)
echo ============================================================
vcover report -code bcesf -totals ucdb\axi_fifo_merged.ucdb
vcover report -code bcesf -bydu ucdb\axi_fifo_merged.ucdb
vcover report -code bcesf -details -file cov_details.txt ucdb\axi_fifo_merged.ucdb
vcover report -html -htmldir covhtmlreport ucdb\axi_fifo_merged.ucdb
echo [PASS] axi_fifo Suite Completed Successfully
exit /b 0
