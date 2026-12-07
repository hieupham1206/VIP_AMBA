# Cac loai tru coverage cho bo test ahblite_axi_bridge_0 (Questa "coverage
# exclude", run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# ahb_if cua testbench (interface cua VIP, khong thuoc IP)
coverage exclude -srcfile ../../../ahb/sv/ahb_if.sv

# clog2: ham constant, tinh luc elaboration cho cac generic
coverage exclude -du time_out -linerange 525-538

# counter_f: moi instance trong cau hinh nay deu noi Count_Down = '0'
coverage exclude -du counter_f -linerange 344-345

# C_AHB_AXI_TIMEOUT = 0: khong co bo dem timeout, timeout_i luon '0'
coverage exclude -du axi_wchannel -linerange 1699-1700
