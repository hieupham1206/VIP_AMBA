# Cac loai tru coverage cho bo test axi_ahblite_bridge_0 (Questa "coverage
# exclude", run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# clog2: ham constant, tinh luc elaboration cho cac generic
coverage exclude -du time_out -linerange 302-315

# ahb_skid_buf: bridge noi skid_stop = '0', yeu cau stop khong bao gio
# duoc bat
coverage exclude -du ahb_skid_buf -linerange 880-883
coverage exclude -du ahb_skid_buf -linerange 916-919
coverage exclude -du ahb_skid_buf -linerange 948-951

# C_DPHASE_TIMEOUT = 0: khong co logic timeout, timeout_inprogress luon '0'
coverage exclude -du ahb_mstr_if -linerange 2378-2379

# transfer 64 bit (doubleword) tren cong AXI 32 bit: AxSIZE khong duoc
# vuot do rong bus du lieu (IHI 0022E A3.4.1)
coverage exclude -du axi_slv_if -linerange 1519-1520
coverage exclude -du ahb_mstr_if -line 3276 -code b
