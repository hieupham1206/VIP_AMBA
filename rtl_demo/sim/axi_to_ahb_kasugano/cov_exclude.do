# Cac loai tru coverage cho bo test axi_to_ahb (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# xin bus khi grant dang thap: hgrant noi cung 1 (AHB-Lite, mot
# master). Cac dong chua phu khac cua bridge chi toi duoc thong qua
# cac loi ma test bat loi da chi ra, nen khong bi loai tru
coverage exclude -du ahb_controller -linerange 104-105
