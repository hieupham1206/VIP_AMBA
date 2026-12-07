# Cac loai tru coverage cho bo test axi_apb_bridge_0 (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# Ham constant (min, clog2): tinh luc elaboration cho cac generic
coverage exclude -du pselect_f   -linerange 163-166
coverage exclude -du axilite_sif -linerange 6095-6108

# Noi co dinh trong testbench: chi noi APB slave 1 (mot VIP slave); input
# cua slave 2-4 bi noi co dinh va testbench assert rang PSEL cua chung luon THAP
coverage exclude -du multiplexor -linerange 4361-4366
coverage exclude -du multiplexor -linerange 4391-4402

# C_DPHASE_TIMEOUT = 0: bo dem timeout data phase khong duoc tao,
# dphase_timeout luon bang 0
coverage exclude -du apb_mif -linerange 6898-6901
