# Tao va map thu vien work
vlib work
vmap work work

# Compile cac component va package UVM
# Gia su QuestaSim tu tim UVM, neu khong thi them flag UVM rieng
vlog -sv -timescale 1ns/1ps -work work +incdir+../sv ../sv/ahb_if.sv
vlog -sv -timescale 1ns/1ps -work work +incdir+../sv ../sv/ahb_pkg.sv

# Compile RTL
vlog -sv -timescale 1ns/1ps -work work ../rtl/ahb_slave_buggy.sv

# Compile testbench
vlog -sv -timescale 1ns/1ps -work work +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_top.sv

# Chay mo phong
vsim -c -voptargs=+acc tb_top -do "run -all; quit"
