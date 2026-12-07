# Cac loai tru coverage cho bo test ahb_inter cua Lattice (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# Ham constant: tinh luc elaboration cho parameter/localparam,
# khong bao gio chay trong mo phong
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_interconnect -linerange 4436-4454
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbiter      -linerange 5047-5090
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbmux       -linerange 6067-6092
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_crossbar     -linerange 7716-7735
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_decoder_comp -linerange 8660-8685
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_fair_arb     -linerange 8888-8911
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_fair_arb     -linerange 8938-8949
# mask_to_clear_one_bit: chi duoc goi voi chi so generate (doi so
# constant), da duoc tinh san luc elaboration
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_crossbar     -linerange 7736-7744

# S*_MAX_BURST_SIZE = 0 (IP duoc sinh ra): bo dem burst khong duoc tao va
# ahbl_max_reached_o / ahbl_cnt_at_step_o bi noi cung 0, nen arbmux khong bao gio
# roi ST_ACTIVE de vao cac trang thai loi gioi han burst ST_ERR0 / ST_ERR1 /
# ST_WAIT_IDLE
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbmux -line 5498 -code b
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbmux -line 5721 -code b
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbmux -line 5723
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_arbmux -linerange 5789-5851

# Noi co dinh trong testbench: input HSEL cua cac cong master (S00/S01) noi
# cung 1 (master AHB-Lite khong co HSEL), nen enable cua decoder luon bang 1
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_decoder      -line 8473 -code b
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_decoder      -line 8479 -code b
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_decoder_comp -line 8658 -code b

# Default slave: nhanh default cua case (cs_sm), thanh ghi trang thai chi nhan
# ST_RDY / ST_ERR0 / ST_ERR1
coverage exclude -du ahb_inter_ipgen_lscc_ahbl_default_slv -linerange 8786-8788
