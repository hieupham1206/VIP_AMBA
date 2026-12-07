@echo off
REM Bridge AHB-Lite sang AXI4 (ahblite_axi_bridge v3.0)
REM RTL cua IP Vivado (vivado_ip\xilinx_rtl) kiem chung bang VIP. Log nam trong logs\.
setlocal EnableDelayedExpansion
if defined QUESTA_HOME set "PATH=%QUESTA_HOME%\win64;%PATH%"
set VIP=..\..\..
set XLIBS=-L work -L unisim -L axi_infrastructure_v1_1_0 -L axi_register_slice_v2_1_37 -L axi_mmu_v2_1_35 -L generic_baseblocks_v2_1_2 -L fifo_generator_v13_2_15 -L axi_data_fifo_v2_1_37 -L axi_protocol_converter_v2_1_38 -L axi_clock_converter_v2_1_36 -L blk_mem_gen_v8_4_13 -L axi_dwidth_converter_v2_1_38 -L axi_crossbar_v2_1_39 -L axi_apb_bridge_v3_0_22 -L axi_ahblite_bridge_v3_0_32 -L ahblite_axi_bridge_v3_0_30 -L xil_defaultlib
if not exist work vlib work
if exist logs rmdir /s /q logs
mkdir logs
if exist ucdb rmdir /s /q ucdb
mkdir ucdb

vsim -c -do "do ../../xilinx_rtl/compile_xilinx_rtl.do ../../xilinx_rtl; quit -f" -l logs\compile_xilinx.log > nul
findstr /c:"** Error" logs\compile_xilinx.log > nul && (echo [ERROR] Xilinx RTL compilation failed & exit /b 1)
vlog -sv -timescale 1ns/1ps -work work  +incdir+%VIP%\ahb\sv +incdir+%VIP%\ahb\tests %VIP%\ahb\sv\ahb_if.sv %VIP%\ahb\sv\ahb_pkg.sv -l logs\compile_ahb.log
if %ERRORLEVEL% NEQ 0 (echo [ERROR] ahb VIP compilation failed & exit /b 1)
vlog -sv -timescale 1ns/1ps -work work  +incdir+%VIP%\axi\sv +incdir+%VIP%\axi\tests %VIP%\axi\sv\axi_if.sv %VIP%\axi\sv\axi_pkg.sv -l logs\compile_axi.log
if %ERRORLEVEL% NEQ 0 (echo [ERROR] axi VIP compilation failed & exit /b 1)
vlog -sv -timescale 1ns/1ps -work work  +incdir+%VIP%\ahb\sv +incdir+%VIP%\ahb\tests +incdir+%VIP%\axi\sv +incdir+%VIP%\axi\tests +incdir+..\..\common +incdir+. tb_top.sv -l logs\compile_tb.log
if %ERRORLEVEL% NEQ 0 (echo [ERROR] Testbench compilation failed & exit /b 1)

set TESTS=vivado_ahb2axi_smoke_test vivado_ahb2axi_rw_test vivado_ahb2axi_burst_test vivado_ahb2axi_err_test vivado_ahb2axi_narrow_test vivado_ahb2axi_rand_test vivado_ahb2axi_stress_test vivado_ahb2axi_error_resp_test
for %%T in (%TESTS%) do (
  echo   - %%T
  vsim -c %XLIBS% -suppress 2685,2718 -coverage -voptargs="+acc" work.tb_top +UVM_TESTNAME=%%T -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" -l logs\%%T.log > nul
)

REM code coverage cua RTL IP: UCDB da merge, report theo design unit, va
REM so lieu sau khi ap cac loai tru trong cov_exclude.do (cov_excluded.txt)
set UCDB_FILES=
for %%T in (%TESTS%) do if exist ucdb\%%T.ucdb set UCDB_FILES=!UCDB_FILES! ucdb\%%T.ucdb
vcover merge ucdb\merged.ucdb !UCDB_FILES! > nul
vcover report -code bcs -bydu -file cov_details.txt ucdb\merged.ucdb > nul
if exist cov_exclude.do (
  vsim -c -viewcov ucdb\merged.ucdb -do "do cov_exclude.do; coverage report -code bcs -bydu -file cov_excluded.txt; quit -f" -l logs\cov_exclude.log > nul
)
exit /b 0
