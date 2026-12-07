# compile.do - script compile cho QuestaSim
# Cach dung: do compile.do

# Tao thu vien work
vlib work

# Compile co bat code coverage
# -cover bcesfx = branch, condition, expression, statement, fsm, toggle
vlog -sv -mfcu +acc \
  +incdir+../sv \
  +incdir+../sv/master \
  +incdir+../sv/slave \
  +incdir+../sv/seq_lib \
  +incdir+../sv/checks \
  +incdir+../sv/coverage \
  +incdir+../sv/scoreboard \
  +incdir+../sv/env \
  +incdir+../tests \
  +define+UVM_NO_DPI \
  -cover bcesfx \
  ../sv/apb_pkg.sv \
  ../tb/apb_slave_buggy.sv \
  ../tb/apb_slave_mem.sv \
  ../tb/tb_top.sv \
  -l logs/compile.log

echo "=== Compilation Complete ==="
