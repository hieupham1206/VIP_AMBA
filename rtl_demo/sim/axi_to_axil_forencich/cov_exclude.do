# Cac loai tru coverage cho bo test axi_to_axil (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# case (state_reg): thanh ghi trang thai khong bao gio duoc gan ma nao khac
coverage exclude -du axi_axil_adapter_rd -line 207 -code b -allfalse
coverage exclude -du axi_axil_adapter_wr -line 230 -code b -allfalse
