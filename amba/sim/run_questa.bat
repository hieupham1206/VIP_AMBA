@echo off
REM run_questa.bat [test] [top]
REM   top: amba_tb_top (chuoi bridge, mac dinh), amba_soc_tb (SoC demo, RTL mo)
REM        hoac amba_xil_soc_tb (SoC demo, IP Xilinx Vivado)
REM   vi du: run_questa.bat amba_soc_test amba_soc_tb
if exist work rmdir /s /q work
if exist transcript del transcript

echo "Compiling the RTL of the Xilinx IPs..."
vsim -c -do "do ../../vivado_ip/xilinx_rtl/compile_xilinx_rtl.do ../../vivado_ip/xilinx_rtl; quit -f" -l compile_xilinx.log > nul
set XLIBS=-L work -L unisim -L axi_infrastructure_v1_1_0 -L axi_register_slice_v2_1_37 -L axi_mmu_v2_1_35 -L generic_baseblocks_v2_1_2 -L fifo_generator_v13_2_15 -L axi_data_fifo_v2_1_37 -L axi_protocol_converter_v2_1_38 -L axi_clock_converter_v2_1_36 -L blk_mem_gen_v8_4_13 -L axi_dwidth_converter_v2_1_38 -L axi_crossbar_v2_1_39 -L axi_apb_bridge_v3_0_22 -L axi_ahblite_bridge_v3_0_32 -L ahblite_axi_bridge_v3_0_30 -L xil_defaultlib

vlib work

echo "Compiling AMBA UVM System..."
vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx

if %errorlevel% neq 0 (
    echo "Compilation Failed!"
    exit /b %errorlevel%
)

set TESTNAME=%1
if "%TESTNAME%"=="" set TESTNAME=amba_system_test
set TOP=%2
if "%TOP%"=="" set TOP=amba_tb_top
echo "Running Simulation %TESTNAME% on %TOP% ..."

if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

vsim -c -coverage %XLIBS% -voptargs="+cover=bcesfx +acc" -do "coverage save -onexit ucdb/%TESTNAME%.ucdb; run -all; quit -f" work.%TOP% +UVM_TESTNAME=%TESTNAME%

vcover report -html -htmldir covhtmlreport ucdb/%TESTNAME%.ucdb
