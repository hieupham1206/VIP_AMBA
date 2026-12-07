# Cac loai tru coverage cho bo test ahb_2_apb cua Lattice (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# read_data_int: khai bao nhung khong bao gio duoc goi (HRDATA lay nguyen PRDATA)
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 203-240
# nhanh default cua write_data_int: chi gom cac cap {HADDR[1:0], HSIZE} ma AHB cam
# (transfer khong can, HSIZE rong hon bus 32 bit)
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 266-267

# Bridge giu HREADYOUT thap trong suot transfer APB (ST_WENABLE /
# ST_RENABLE chi lay no tu PREADY o chu ky roi khoi trang thai), nen
# khong co transfer AHB nao duoc nhan khi transfer APB dang chay:
# ahbl_req_rdy_w bang 0 trong ST_WENABLE / ST_RENABLE, buff_valid_r khong bao gio
# toi 2'b11, va cac trang thai ghi pipeline ST_WRITEP / ST_WENABLEP khong bao gio
# duoc vao
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 292-308
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 315 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 316
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 318 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 319
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 323 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 324
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 341 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 342
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 405 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 407
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 411-440
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 452 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 454-455
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 459 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 460 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 464 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 465
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 521 -code b
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -line 524 -code b

# nhanh default cua case (ns_ahbl_sm): trang thai ke tiep luon la mot trong cac
# trang thai da ma hoa
coverage exclude -du ahb_2_apb_ipgen_lscc_ahbl2apb -linerange 490-493
