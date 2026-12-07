# Cac loai tru coverage cho bo test ahb_memory (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# HSIZE rong hon 32 bit: bus du lieu AHB rong 32 bit va HSIZE khong duoc
# vuot qua (AHB 3.4)
coverage exclude -du ahb3lite_sram1rw -linerange 175-179
coverage exclude -du ahb3lite_sram1rw -linerange 199-203
coverage exclude -du ahb3lite_sram1rw -linerange 228-232
# address_offset(): chi duoc tinh voi hang so HDATA_SIZE = 32
coverage exclude -du ahb3lite_sram1rw -line 150
coverage exclude -du ahb3lite_sram1rw -line 159
# HREADY thap: bo nho la slave duy nhat, HREADY = HREADYOUT cua chinh no = 1
coverage exclude -du ahb3lite_sram1rw -line 291
# HREADY thap (cung ly do voi dong 291)
coverage exclude -du ahb3lite_sram1rw -line 295 -code b -allfalse
coverage exclude -du ahb3lite_sram1rw -line 303 -code b -allfalse
# RAM read enable thap: re_i la HSEL, testbench noi cung bang 1
coverage exclude -du rl_ram_1r1w -line 51 -code b -allfalse
