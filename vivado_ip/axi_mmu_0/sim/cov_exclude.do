# Cac loai tru coverage cho bo test axi_mmu_0 (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# f_ceil_log2: ham constant, tinh luc elaboration cho localparam
coverage exclude -du axi_mmu_v2_1_35_top -linerange 726-737
# decode_address: vung duy nhat co kich thuoc khac 0 (C_RANGE_SIZE = 16),
# nhanh null-range khong bao gio duoc dung
coverage exclude -du axi_mmu_v2_1_35_addr_decoder -line 91 -code b
coverage exclude -du axi_mmu_v2_1_35_addr_decoder -line 92
# decerr_slave: case (write_cs) / case (read_cs) "all false": thanh ghi trang
# thai chi nhan cac trang thai da ma hoa
coverage exclude -du axi_mmu_v2_1_35_decerr_slave -line 360 -code b -allfalse
coverage exclude -du axi_mmu_v2_1_35_decerr_slave -line 426 -code b -allfalse
