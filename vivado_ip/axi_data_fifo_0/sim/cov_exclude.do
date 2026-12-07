# Cac loai tru coverage cho bo test axi_data_fifo_0 (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# f_ceil_log2: ham constant, tinh luc elaboration cho localparam
coverage exclude -du axi_data_fifo_v2_1_37_axi_data_fifo -linerange 1435-1446
