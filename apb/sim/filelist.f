// Filelist de compile VIP APB (QuestaSim)
// Cach dung: vlog -f filelist.f

// Duong dan include cua source VIP APB
+incdir+../sv
+incdir+../sv/master
+incdir+../sv/slave
+incdir+../sv/seq_lib
+incdir+../sv/checks
+incdir+../sv/coverage
+incdir+../sv/scoreboard
+incdir+../sv/env
+incdir+../tests

// Package VIP APB (include tat ca file source)
../sv/apb_pkg.sv

// DUT: bo nho tham chieu (mac dinh) va slave co loi (+APB_DUT=BUGGY)
../tb/apb_slave_mem.sv
../tb/apb_slave_buggy.sv

// Testbench top
../tb/tb_top.sv
