# Cac loai tru coverage cho bo test axi_dwidth_converter_0 (Questa "coverage
# exclude", run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# a_upsizer: cac nhanh 3'b011-3'b111 cua case (AxSIZE) (8 toi 128 byte moi beat) tren
# cong slave 32 bit; AxSIZE khong duoc vuot do rong bus du lieu
# (IHI 0022E A3.4.1)
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 3884-3888
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 3906-3915
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 3936-3945
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 3957-3961
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 3979-3988
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 4005-4014
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -linerange 4432-4436

# log2: ham constant, tinh luc elaboration cho localparam
coverage exclude -du axi_dwidth_converter_v2_1_38_axi_upsizer -linerange 13061-13072
# hai lenh case do da du cho AxSIZE 3 bit: nhanh
# "all false" cua chung khong the xay ra
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -line 3899 -code b -allfalse
coverage exclude -du axi_dwidth_converter_v2_1_38_a_upsizer -line 3972 -code b -allfalse
