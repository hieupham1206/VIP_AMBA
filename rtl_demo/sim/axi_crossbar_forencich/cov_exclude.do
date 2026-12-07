# Cac loai tru coverage cho bo test axi_crossbar (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# calcBaseAddrs: tinh dia chi base mac dinh khi M_BASE_ADDR = 0; testbench
# cho base tuong minh, nen ham nay khong bao gio duoc goi
coverage exclude -du axi_crossbar_addr -linerange 120-142
# khoi initial: kiem tra parameter ($error / $finish) chi chay mot lan luc 0,
# ket qua co dinh theo parameter
coverage exclude -du axi_crossbar_addr -linerange 149-230
coverage exclude -du axi_crossbar_rd -linerange 156-168
coverage exclude -du axi_crossbar_wr -linerange 174-186
# case (state_reg): thanh ghi chi nhan STATE_IDLE / STATE_DECODE
coverage exclude -du axi_crossbar_addr -line 331 -code b -allfalse
