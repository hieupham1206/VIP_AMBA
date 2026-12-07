# sim.do - script mo phong cho QuestaSim
# Cach dung: vsim -do sim.do
# Chay test demo, luu coverage, xuat report HTML

# Cau hinh
set TEST apb_buggy_slave_test
set VERBOSITY UVM_MEDIUM

# Tao thu muc
file mkdir logs
file mkdir ucdb

# Load mo phong co coverage
vsim -coverage -voptargs="+cover=bcesfx +acc" \
  +UVM_TESTNAME=$TEST \
  +UVM_VERBOSITY=$VERBOSITY \
  -sv_seed 12345 \
  -wlf vsim.wlf \
  work.tb_top

# Them tin hieu vao wave (tuy chon, khi chay tuong tac)
# do wave.do

# Bat luu coverage khi thoat
coverage save -onexit ucdb/$TEST.ucdb

# Log tat ca tin hieu de xem wave
log -r /*

# Chay mo phong
run -all

# Xuat report coverage HTML
vcover report -html -output covhtmlreport -details -annotate -all ucdb/$TEST.ucdb

# In tom tat
echo ""
echo "=== SIMULATION COMPLETE ==="
echo "  Log:      logs/sim_$TEST.log"
echo "  UCDB:     ucdb/$TEST.ucdb"
echo "  Coverage: covhtmlreport/index.html"
echo "  Waves:    vsim.wlf"
echo ""

# quit -f
