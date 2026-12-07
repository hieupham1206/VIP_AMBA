vlib work
vmap work work
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_if.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../sv ../sv/ahb_pkg.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work ../rtl/ahb_slave_buggy.sv ../rtl/ahb_slave_mem.sv
vlog -sv -timescale 1ns/1ps -cover bcesfx -work work +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_top.sv
set TESTNAME=%1
if "%TESTNAME%"=="" set TESTNAME=ahb_buggy_slave_test

if not exist ucdb mkdir ucdb
if not exist covhtmlreport mkdir covhtmlreport

vsim -c -coverage -voptargs="+cover=bcesfx +acc" tb_top +UVM_TESTNAME=%TESTNAME% -do "coverage save -onexit ucdb/%TESTNAME%.ucdb; run -all; quit -f"
vcover report -html -htmldir covhtmlreport ucdb/%TESTNAME%.ucdb
