@echo off
REM Script chay tat ca test sequence rieng le cua APB

echo +-----------------------------------------------+
echo ! Compiling APB VIP Environment...              !
echo +-----------------------------------------------+
vlib work
vlog -sv -mfcu +acc +incdir+../sv +incdir+../sv/master +incdir+../sv/slave +incdir+../sv/seq_lib +incdir+../sv/checks +incdir+../sv/coverage +incdir+../sv/scoreboard +incdir+../sv/env +incdir+../tests +define+UVM_NO_DPI -cover bcesfx ../sv/apb_pkg.sv ../tb/apb_slave_buggy.sv ../tb/apb_slave_mem.sv ../tb/tb_top.sv

echo.
echo +-----------------------------------------------+
echo ! Running apb_sanity_test                       !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_sanity_test -do "run -all; quit -f" work.tb_top -l logs/apb_sanity_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo +-----------------------------------------------+
echo ! Running apb_burst_test                        !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_burst_test -do "run -all; quit -f" work.tb_top -l logs/apb_burst_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo +-----------------------------------------------+
echo ! Running apb_random_test                       !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_random_test -do "run -all; quit -f" work.tb_top -l logs/apb_random_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo +-----------------------------------------------+
echo ! Running apb_back2back_test                    !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_back2back_test -do "run -all; quit -f" work.tb_top -l logs/apb_back2back_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo +-----------------------------------------------+
echo ! Running apb_addr_sweep_test                   !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_addr_sweep_test -do "run -all; quit -f" work.tb_top -l logs/apb_addr_sweep_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo +-----------------------------------------------+
echo ! Running apb_regression_test                   !
echo +-----------------------------------------------+
vsim -c -voptargs="+acc" +UVM_TESTNAME=apb_regression_test -do "run -all; quit -f" work.tb_top -l logs/apb_regression_test.log
if %errorlevel% neq 0 echo TEST FAILED!

echo.
echo ==============================================================
echo ALL TESTS FINISHED! Check the logs/ folder for detailed outputs.
echo ==============================================================
