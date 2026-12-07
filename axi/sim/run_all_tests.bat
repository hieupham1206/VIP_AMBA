@echo off
REM ==============================================================
REM Script chay tat ca test AXI va merge coverage
REM ==============================================================

if exist logs rmdir /s /q logs
mkdir logs

if exist ucdb rmdir /s /q ucdb
mkdir ucdb

if exist covhtmlreport rmdir /s /q covhtmlreport
mkdir covhtmlreport

echo +-----------------------------------------------+
echo ! Compiling AXI VIP Environment...              !
echo +-----------------------------------------------+
vlib work
vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx -l logs/compile.log
vlog -work work -f filelist_vip.f -L mtiUvm -timescale 1ns/1ps -l logs/compile_vip.log

set TESTS=axi_sanity_test axi_ooo_test axi_rtl_test axi_mixed_burst_test axi_err_inj_test axi_exclusive_test axi_lite_test axi_unaligned_narrow_test

for %%T in (%TESTS%) do (
    echo.
    echo +-----------------------------------------------+
    echo ! Running %%T                       
    echo +-----------------------------------------------+
    vsim -c -coverage -voptargs="+cover=bcesfx +acc" -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" work.tb_top +UVM_TESTNAME=%%T -l logs/%%T.log
    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul || echo TEST %%T FAILED!
)

REM Test san loi tren RAM co loi, va cac test VIP-VIP tren tb_vip (slave active)
vsim -c -coverage -voptargs="+cover=bcesfx +acc" -do "coverage save -onexit ucdb/axi_buggy_ram_test.ucdb; run -all; quit -f" work.tb_top +UVM_TESTNAME=axi_buggy_ram_test +AXI_DUT=BUGGY -l logs/axi_buggy_ram_test.log
for %%T in (axi_vip_ooo_test axi_vip_exclusive_test axi_vip_err_resp_test) do (
    vsim -c -coverage -voptargs="+cover=bcesfx +acc" -do "coverage save -onexit ucdb/%%T.ucdb; run -all; quit -f" work.tb_vip +UVM_TESTNAME=%%T -l logs/%%T.log
    findstr /C:"UVM_ERROR :    0" logs\%%T.log >nul || echo TEST %%T FAILED!
)

echo.
echo +-----------------------------------------------+
echo ! Merging Coverage and Generating HTML Report   !
echo +-----------------------------------------------+
vcover merge ucdb/merged.ucdb ucdb/axi_sanity_test.ucdb ucdb/axi_ooo_test.ucdb ucdb/axi_rtl_test.ucdb ucdb/axi_mixed_burst_test.ucdb ucdb/axi_err_inj_test.ucdb ucdb/axi_exclusive_test.ucdb ucdb/axi_lite_test.ucdb ucdb/axi_unaligned_narrow_test.ucdb ucdb/axi_buggy_ram_test.ucdb ucdb/axi_vip_ooo_test.ucdb ucdb/axi_vip_exclusive_test.ucdb ucdb/axi_vip_err_resp_test.ucdb
vcover report -html -htmldir covhtmlreport ucdb/merged.ucdb

echo.
echo ==============================================================
echo ALL TESTS FINISHED! 
echo Logs are in logs/
echo Coverage report is in covhtmlreport/
echo ==============================================================
