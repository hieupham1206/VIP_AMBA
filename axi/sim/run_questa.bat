@echo off
REM Don dep
if exist work rmdir /s /q work
if exist transcript del transcript

REM Tao thu vien
vlib work

set TESTNAME=%1
if "%TESTNAME%"=="" set TESTNAME=axi_sanity_test

if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

REM Compile
vlog -work work -f filelist.f -L mtiUvm -timescale 1ns/1ps -cover bcesfx
vlog -work work -f filelist_vip.f -L mtiUvm -timescale 1ns/1ps

REM Tham so thu 2 (tuy chon): top (mac dinh work.tb_top, work.tb_vip cho test VIP-VIP), thu 3: plusarg them
set TOP=%2
if "%TOP%"=="" set TOP=work.tb_top

REM Mo phong
vsim -c -coverage -voptargs="+cover=bcesfx +acc" -do "coverage save -onexit ucdb/%TESTNAME%.ucdb; run -all; quit -f" %TOP% +UVM_TESTNAME=%TESTNAME% %3

if %errorlevel% neq 0 (
    echo Simulation failed
) else (
    echo Simulation finished successfully
    vcover report -html -htmldir covhtmlreport ucdb/%TESTNAME%.ucdb
)
