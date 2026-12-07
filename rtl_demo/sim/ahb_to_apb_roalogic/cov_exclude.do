# Cac loai tru coverage cho bo test ahb_to_apb_roalogic (Questa "coverage exclude",
# run_*.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# HSIZE rong hon 32 bit: bus du lieu AHB rong 32 bit va HSIZE khong duoc
# vuot qua (AHB 3.4)
coverage exclude -du ahb3lite_apb_bridge -linerange 223-227
coverage exclude -du ahb3lite_apb_bridge -linerange 272-276
# address_mask(): chi duoc goi voi HDATA_SIZE / PDATA_SIZE = 32
coverage exclude -du ahb3lite_apb_bridge -linerange 240-244
coverage exclude -du ahb3lite_apb_bridge -linerange 246-247
# HSEL noi cung 1 va bridge la slave duy nhat (HREADY = HREADYOUT, cao
# khi bridge ranh)
coverage exclude -du ahb3lite_apb_bridge -line 338
# Response loi APB: slave APB (apb_gpio) lai PSLVERR = 0
coverage exclude -du ahb3lite_apb_bridge -linerange 354-358
coverage exclude -du ahb3lite_apb_bridge -linerange 372-376
# nhieu beat APB cho mot transfer AHB: chi khi HDATA_SIZE > PDATA_SIZE
coverage exclude -du ahb3lite_apb_bridge -line 495
coverage exclude -du ahb3lite_apb_bridge -linerange 501-505
# case (ahb_fsm) / case (HTRANS) / case (apb_fsm): moi gia tri cua HTRANS 2 bit
# deu duoc liet ke, va thanh ghi trang thai khong nhan ma nao khac
coverage exclude -du ahb3lite_apb_bridge -line 317 -code b -allfalse
coverage exclude -du ahb3lite_apb_bridge -line 331 -code b -allfalse
coverage exclude -du ahb3lite_apb_bridge -line 446 -code b -allfalse
# APB access phase voi PREADY thap: slave APB (apb_gpio) lai PREADY = 1
coverage exclude -du ahb3lite_apb_bridge -line 474 -code b -allfalse
