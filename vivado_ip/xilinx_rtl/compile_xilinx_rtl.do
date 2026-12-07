# Compile cac source RTL mo phong cua cac IP Vivado (export_simulation cua
# Vivado 2026.1) vao ./xlib/<library>, theo thu tu compile cua ban export.
# Cach dung (chay tu thu muc sim cua bo test):
#   vsim -c -do "do ../../xilinx_rtl/compile_xilinx_rtl.do ../../xilinx_rtl; quit -f"
# Source giu nguyen, khong sua. Khong compile: XPM va RTL cua fifo_generator
# (cac cau hinh IP nay khong can). Cac bridge VHDL chi tham chieu thu vien unisim (khong
# instance primitive nao), nen chi can mot thu vien rong.
set X $1
set V "-incr -modelsimini modelsim.ini +incdir+$X/include"
# code coverage (statement, branch, condition) tren RTL cua cac IP; cac model
# mo phong behavioural cua fifo_generator va blk_mem_gen thi compile
# khong co coverage
set C "+cover=bcs"
set LIBS {unisim axi_infrastructure_v1_1_0 axi_register_slice_v2_1_37 axi_mmu_v2_1_35
          generic_baseblocks_v2_1_2 fifo_generator_v13_2_15 axi_data_fifo_v2_1_37
          axi_protocol_converter_v2_1_38 axi_clock_converter_v2_1_36 blk_mem_gen_v8_4_13
          axi_dwidth_converter_v2_1_38 axi_crossbar_v2_1_39 axi_apb_bridge_v3_0_22
          axi_ahblite_bridge_v3_0_32 ahblite_axi_bridge_v3_0_30 xil_defaultlib}
if {![file exists xlib]} { file mkdir xlib }
foreach l $LIBS { if {![file exists xlib/$l]} { vlib xlib/$l } }
# ghi mapping thu vien mot lan (moi thu vien goi vmap mot lan se ghi lai
# modelsim.ini moi lan, tren thu muc dong bo se bi mat dong)
set f [open $env(MODEL_TECH)/../modelsim.ini r]; set ini [read $f]; close $f
set maps "\[Library\]\nwork = work\n"
foreach l $LIBS { append maps "$l = xlib/$l\n" }
regsub {\[Library\]\n} $ini $maps ini
set f [open modelsim.ini w]; puts -nonewline $f $ini; close $f

eval vlog -work axi_infrastructure_v1_1_0      $V $C $X/axi_register_slice_0/hdl/axi_infrastructure_v1_1_vl_rfs.v
eval vlog -work axi_register_slice_v2_1_37     $V $C $X/axi_register_slice_0/hdl/axi_register_slice_v2_1_rfs.v
eval vlog -work axi_mmu_v2_1_35                $V $C $X/axi_mmu_0/hdl/axi_mmu_v2_1_vl_rfs.v
eval vlog -work generic_baseblocks_v2_1_2      $V $C $X/axi_dwidth_converter_0/hdl/generic_baseblocks_v2_1_rfs.v
eval vlog -work fifo_generator_v13_2_15        $V $X/axi_dwidth_converter_0/simulation/fifo_generator_vlog_beh.v
eval vlog -work axi_data_fifo_v2_1_37          $V $C $X/axi_dwidth_converter_0/hdl/axi_data_fifo_v2_1_vl_rfs.v
eval vlog -work axi_protocol_converter_v2_1_38 $V $C $X/axi_dwidth_converter_0/hdl/axi_protocol_converter_v2_1_vl_rfs.v
eval vlog -work axi_clock_converter_v2_1_36    $V $C $X/axi_dwidth_converter_0/hdl/axi_clock_converter_v2_1_vl_rfs.v
eval vlog -work blk_mem_gen_v8_4_13            $V $X/axi_dwidth_converter_0/simulation/blk_mem_gen_v8_4.v
eval vlog -work axi_dwidth_converter_v2_1_38   $V $C $X/axi_dwidth_converter_0/hdl/axi_dwidth_converter_v2_1_vl_rfs.v
eval vlog -work axi_crossbar_v2_1_39           $V $C $X/axi_crossbar_0/hdl/axi_crossbar_v2_1_vl_rfs.v
eval vlog -work xil_defaultlib $V $C $X/axi_register_slice_0/sim/axi_register_slice_0.v $X/axi_mmu_0/sim/axi_mmu_0.v \
    $X/axi_dwidth_converter_0/sim/axi_dwidth_converter_0.v $X/axi_data_fifo_0/sim/axi_data_fifo_0.v \
    $X/axi_crossbar_0/sim/axi_crossbar_0.v
vcom -modelsimini modelsim.ini -work axi_apb_bridge_v3_0_22 -93 -cover bcs $X/axi_apb_bridge_0/hdl/axi_apb_bridge_v3_0_rfs.vhd
vcom -modelsimini modelsim.ini -work axi_ahblite_bridge_v3_0_32 -93 -cover bcs $X/axi_ahblite_bridge_0/hdl/axi_ahblite_bridge_v3_0_rfs.vhd
vcom -modelsimini modelsim.ini -work ahblite_axi_bridge_v3_0_30 -93 -cover bcs $X/ahblite_axi_bridge_0/hdl/ahblite_axi_bridge_v3_0_rfs.vhd
vcom -modelsimini modelsim.ini -work xil_defaultlib -93 $X/axi_apb_bridge_0/sim/axi_apb_bridge_0.vhd $X/axi_ahblite_bridge_0/sim/axi_ahblite_bridge_0.vhd \
    $X/ahblite_axi_bridge_0/sim/ahblite_axi_bridge_0.vhd
