# Cac loai tru coverage cho bo test ahb_to_apb (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# ST_WAIT va cac nhanh chuyen sang no: PCLKEN la hang 1'b1 ben trong
# AHB_APB_BRIDGE (clock APB = clock AHB), nen bridge khong bao gio doi
# clock enable cua APB
coverage exclude -du AHB_APB_BRIDGE -line 76
coverage exclude -du AHB_APB_BRIDGE -linerange 78-80
coverage exclude -du AHB_APB_BRIDGE -line 84
coverage exclude -du AHB_APB_BRIDGE -line 101
# ST_ACCESS voi PREADY thap: slave APB (apb_gpio) lai PREADY = 1
coverage exclude -du AHB_APB_BRIDGE -line 81
