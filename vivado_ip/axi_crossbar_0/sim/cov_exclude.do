# Cac loai tru coverage cho bo test axi_crossbar_0 (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (cov_details.txt) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# Ham constant: tinh luc elaboration cho parameter / localparam,
# khong bao gio chay trong mo phong
coverage exclude -du axi_crossbar_v2_1_39_addr_arbiter    -linerange 455-481
coverage exclude -du axi_crossbar_v2_1_39_addr_decoder    -linerange 855-865
coverage exclude -du axi_crossbar_v2_1_39_crossbar        -linerange 2414-2475
coverage exclude -du axi_crossbar_v2_1_39_si_transactor   -linerange 3881-3916
coverage exclude -du axi_crossbar_v2_1_39_wdata_mux       -linerange 4582-4591
coverage exclude -du axi_crossbar_v2_1_39_wdata_router    -linerange 4756-4765
coverage exclude -du axi_crossbar_v2_1_39_axi_crossbar    -linerange 5132-5258
coverage exclude -du axi_crossbar_v2_1_39_axi_crossbar    -linerange 5275-5322
# f_extend_ID: IP sinh ra khong co ID (C_S_AXI_THREAD_ID_WIDTH = 0),
# chi nhanh dau tien cua bieu thuc duoc dung
coverage exclude -du axi_crossbar_v2_1_39_axi_crossbar    -linerange 5262-5272

# decode_address: chi gen_no_comparator_static goi; decoder duoc dung
# tu cac instance comparator_static (C_FAMILY = "rtl")
coverage exclude -du axi_crossbar_v2_1_39_addr_decoder    -linerange 831-852
# f_mux4: chi cac mux carry-chain cua cac dong FPGA goi; dong
# "rtl" dung mux behavioural
coverage exclude -du generic_baseblocks_v2_1_2_mux_enc    -linerange 2476-2492

# axic_reg_srl_fifo: C_USE_FULL = 0, nhanh back-pressure almost-full khong
# duoc tao
coverage exclude -du axi_data_fifo_v2_1_37_axic_reg_srl_fifo -line 1037 -code b
coverage exclude -du axi_data_fifo_v2_1_37_axic_reg_srl_fifo -line 1040

# decerr_slave: case (write_cs) / case (read_cs) "all false": thanh ghi trang
# thai chi nhan cac trang thai da ma hoa
coverage exclude -du axi_crossbar_v2_1_39_decerr_slave -line 3626 -code b -allfalse
coverage exclude -du axi_crossbar_v2_1_39_decerr_slave -line 3667 -code b -allfalse
