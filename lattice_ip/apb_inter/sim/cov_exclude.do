# Cac loai tru coverage cho bo test apb_inter cua Lattice (Questa "coverage exclude",
# run_questa.bat ap len UCDB da merge o che do -viewcov).
# Chi loai code ma khong stimulus hop le nao toi duoc trong cau hinh nay;
# moi dong deu ghi ly do. Report goc (vcover report) van giu;
# cov_excluded.txt cho so lieu sau khi loai tru.

# clog2: ham constant, tinh luc elaboration cho localparam, khong bao gio
# chay trong mo phong
coverage exclude -du apb_inter_ipgen_lscc_apb_interconnect -linerange 573-591
coverage exclude -du apb_inter_ipgen_lscc_apb_arbiter      -linerange 923-941
coverage exclude -du apb_inter_ipgen_lscc_apb_arbmux       -linerange 1426-1444
coverage exclude -du apb_inter_ipgen_lscc_apb_crossbar     -linerange 2090-2108
coverage exclude -du apb_inter_ipgen_lscc_apb_decoder_comp -linerange 3014-3039

# arbmux ST_REQ, nhanh if (|gnt_w) sai: ST_REQ chi vao tu ST_IDLE khi
# arb_en = 1 va req_in khac 0; arbiter chot grant one-hot cho cung
# cac request (mask giong het) o canh do, va master APB giu PSEL
# toi khi transfer xong, nen gnt_w khong bao gio bang 0 trong ST_REQ
coverage exclude -du apb_inter_ipgen_lscc_apb_arbmux -line 1347 -code b -allfalse
