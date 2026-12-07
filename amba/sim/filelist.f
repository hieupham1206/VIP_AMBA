+incdir+../../axi/sv
+incdir+../../axi/sv/master
+incdir+../../axi/sv/slave
+incdir+../../axi/sv/env
+incdir+../../axi/sv/seq_lib
+incdir+../../axi/sv/checks
+incdir+../../axi/sv/coverage
+incdir+../../axi/sv/scoreboard
+incdir+../../ahb/sv
+incdir+../../ahb/sv/master
+incdir+../../ahb/sv/slave
+incdir+../../ahb/sv/seq_lib
+incdir+../../ahb/sv/checks
+incdir+../../apb/sv
+incdir+../../apb/sv/master
+incdir+../../apb/sv/slave
+incdir+../../apb/sv/env
+incdir+../../apb/sv/seq_lib
+incdir+../../apb/sv/checks
+incdir+../sv
+incdir+../tests
+incdir+../rtl

../../axi/sv/axi_pkg.sv
../../axi/sv/axi_if.sv

../../ahb/sv/ahb_if.sv
../../ahb/sv/ahb_pkg.sv

../../apb/sv/apb_pkg.sv

../amba_pkg.sv

// Mo hinh bo nho APB cua cac testbench
../rtl/apb_mem_slave.sv

// RTL ben thu ba (giu nguyen): bridge AXI->AHB (KasuganoSoraaa), bridge AHB->APB
// va APB mux (Roa Logic), AXI crossbar (A. Forencich), AHB interconnect (Lattice)
../../rtl_demo/axi_to_ahb_kasugano/fifo_wrapper.v
../../rtl_demo/axi_to_ahb_kasugano/addr_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/data_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/id_send_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/size_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/write_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/rdata_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/resp_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/id_resp_fifo.v
../../rtl_demo/axi_to_ahb_kasugano/axi2fifo.v
../../rtl_demo/axi_to_ahb_kasugano/fifo2axi.v
../../rtl_demo/axi_to_ahb_kasugano/axi_controller.v
../../rtl_demo/axi_to_ahb_kasugano/ahb_controller.v
../../rtl_demo/axi_to_ahb_kasugano/axi2ahb_bridge_top.v
../../rtl_demo/axi_crossbar_forencich/arbiter.v
../../rtl_demo/axi_crossbar_forencich/priority_encoder.v
../../rtl_demo/axi_crossbar_forencich/axi_register_rd.v
../../rtl_demo/axi_crossbar_forencich/axi_register_wr.v
../../rtl_demo/axi_crossbar_forencich/axi_crossbar_addr.v
../../rtl_demo/axi_crossbar_forencich/axi_crossbar_rd.v
../../rtl_demo/axi_crossbar_forencich/axi_crossbar_wr.v
../../rtl_demo/axi_crossbar_forencich/axi_crossbar.v
../../lattice_ip/ahb_inter/rtl/ahb_inter.v
../../rtl_demo/ahb_to_apb_roalogic/ahb3lite_pkg.sv
../../rtl_demo/apb_mux_roalogic/apb_mux.sv
../../rtl_demo/ahb_to_apb_roalogic/ahb3lite_apb_bridge.sv

// phan noi cua testbench: lane 32 bit quanh bridge AXI->AHB 64 bit
../tb/axi2ahb_kasugano_wrap.sv

// testbench: chuoi bridge (amba_tb_top), cac SoC demo (amba_soc_tb: RTL mo
// cua ben thu ba; amba_xil_soc_tb: IP Xilinx Vivado, compile bang
// vivado_ip/xilinx_rtl/compile_xilinx_rtl.do vao ./xlib)
../tb/amba_tb_top.sv
../tb/amba_soc_tb.sv
../tb/amba_xil_soc_tb.sv
