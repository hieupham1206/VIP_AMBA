# Cac loai tru coverage cho bo test axi_to_apb (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# APB access phase voi PREADY thap: slave APB (apb_gpio) lai PREADY = 1
coverage exclude -du axil2apb -line 229 -code b -allfalse
