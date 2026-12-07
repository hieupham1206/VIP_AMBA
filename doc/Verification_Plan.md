# AMBA VIP — Verification Plan

Tài liệu này liệt kê các tính năng cần kiểm chứng của ba VIP (APB, AHB, AXI4/AXI4-Lite) và hệ thống AXI→AHB→APB. Với mỗi tính năng, bảng ghi test thực hiện, cơ chế phát hiện lỗi (rule của protocol checker, scoreboard, kiểm tra riêng trong test) và điểm coverage dùng để xác nhận tình huống đã thực sự xảy ra.

Tên test là tên trong `scripts/run_full_regression.ps1`. Hậu tố `#vip` nghĩa là test chạy với slave VIP active thay cho RTL. Hậu tố `#w128` nghĩa là test chạy trên bản build bus dữ liệu 128 bit. Các test đánh dấu **(R)** là test ngẫu nhiên có ràng buộc. Regression chạy chúng với mọi seed của tham số `-Seeds` (mặc định 12345, 1, 2, 3). Các test còn lại chạy với seed 12345.

## 1. Tiêu chí hoàn thành

| Tiêu chí | Cách đo |
|---|---|
| Mọi test trong regression PASS | `regression/results/summary.txt`: UVM_ERROR = 0 và UVM_FATAL = 0 cho mọi log; log thiếu tính là FAIL |
| Test cố ý gây lỗi phát hiện đủ lỗi mong đợi | `+VIP_EXPECT` / `vip_expect`: lỗi mong đợi in `BUG DETECTED`, lỗi mong đợi không xảy ra sinh `VIP_EXPECT_MISS` (UVM_ERROR) |
| Mỗi rule của checker bắt được vi phạm của nó | checker selftest: APB 29/29, AHB 44/44, AXI 134/134 (133 quy tắc thủ tục và tên SVA `NO_X_VALID`), cùng các kiểm tra âm cho tình huống hợp lệ mà quy tắc phải bỏ qua |
| Test ngẫu nhiên ổn định theo seed | các test (R) PASS với mọi seed của `-Seeds`; seed được ghi trong cột `Seed` của `results.csv` |
| Tình huống mục tiêu thực sự xảy ra | functional coverage gộp theo từng VIP đạt 100% (`regression/results/func_cov_<vip>.txt`, mục 6), cover property, và các bộ đếm mà test tự kiểm tra (BUSY, outstanding, out-of-order, transfer khoá) |

## 2. APB (IHI 0024, APB3/APB4)

| Tính năng | Test | Phát hiện lỗi | Coverage / xác nhận |
|---|---|---|---|
| Ghi/đọc cơ bản, pha SETUP→ACCESS | `apb_sanity_test`, `apb_vip_sanity_test` | `SETUP_TO_ACCESS`, `PENABLE_ONE_CYCLE`, scoreboard | `cp_direction`, `c_write`, `c_read` |
| Wait state (PREADY) và độ ổn định tín hiệu trong ACCESS | `apb_active_slave_test`, `apb_vip_cb_err_inj_test` | `*_STABLE_IN_ACCESS`, `PREADY_TIMEOUT` | `c_wait_state` |
| Truyền liên tiếp, không IDLE | `apb_back2back_test` | checker | `apb_back2back_cg`, `c_back2back` |
| PSTRB (ghi từng byte), PPROT | `apb_random_test` (R), `apb_regression_test` | `PSTRB_READ_ZERO`, scoreboard theo byte | `cp_strb`, `cp_prot`, `c_sparse_wr` |
| PSLVERR | `apb_vip_slave_error_test`, `apb_buggy_slave_test` | `PSLVERR_*` | `cp_response`, `c_slverr` |
| Quét dải địa chỉ | `apb_addr_sweep_test` | `PADDR_ALIGNMENT`, scoreboard | `cp_addr_align` |
| Master vi phạm giao thức (tiêm lỗi qua callback) | `apb_vip_cb_err_inj_test` | phải phát hiện `PENABLE_SETUP_DEASSERT`, `PADDR_STABLE_IN_ACCESS`, `TRANSFER_ABORTED`, `PSTRB_READ_ZERO` | danh sách lỗi mong đợi |
| Master VIP gặp lỗi phía master/slave | `apb_vip_master_error_test`, `apb_vip_slave_error_test` | lỗi mong đợi | — |
| Slave vi phạm giao thức (callback phía slave) | `apb_vip_slave_cb_err_inj_test` | phải phát hiện `PSLVERR_BEFORE_PREADY`, `PSLVERR_OUTSIDE_ACCESS`, `NO_X_PRDATA`, lỗi dữ liệu của scoreboard | danh sách lỗi mong đợi |
| RAL adapter (reset, bit-bash, ghi/đọc), mirror cập nhật bằng predictor | `apb_vip_ral_test` | `uvm_reg_hw_reset_seq`, `uvm_reg_bit_bash_seq`, so sánh với giá trị đã ghi | scoreboard |
| Mô hình thanh ghi của một IP qua hook `create_regmodel()` | `apb_gpio_ral_test` (benchmark `apb_gpio_roalogic`) | `uvm_reg_hw_reset_seq`, mirror check mọi thanh ghi sau mỗi lần ghi ngẫu nhiên | — |
| Test dựng sẵn trên testbench khác (tái sử dụng) | `apb_addr_sweep_test`, `apb_back2back_test` trên Lattice `apb_feed` | scoreboard, self-check của sequence | — |
| Reset giữa lưu lượng (`+VIP_RESET_AT`) | `apb_vip_reset_test` (R) | item bị cắt trả về với `aborted = 1`; scoreboard kiểm tra ghi/đọc sau reset; test báo lỗi nếu không thấy reset hoặc không có item bị huỷ | `RESET_VALUES_*` từ sườn thứ hai của reset |
| Từng rule của checker | `apb_checker_selftest` | 29/29 rule | — |

## 3. AHB (IHI 0033A, AHB-Lite)

| Tính năng | Test | Phát hiện lỗi | Coverage / xác nhận |
|---|---|---|---|
| SINGLE, INCR, INCR4/8/16, WRAP4/8/16 | `ahb_buggy_slave_test`, `ahb_wrap_1kb_test`, `ahb_random_burst_test` (R) | `BURST_ADDR_SEQ`, `BURST_LENGTH`, `BURST_*_CONST`, `BURST_1KB_BOUNDARY`, scoreboard | `cp_burst`, `cx_burst_size`, `cx_burst_write`, `c_seq_beat` |
| Kích thước truyền hẹp, căn chỉnh | `ahb_random_burst_test` (R) | `ALIGNMENT`, `HSIZE_LIMIT`, scoreboard theo lane | `cp_size`, `c_narrow` |
| Khoảng IDLE trước burst (`delay`) | `ahb_random_burst_test` (R) | checker, scoreboard | `cp_idle` |
| Truyền khoá (`HMASTLOCK`), IDLE sau chuỗi khoá | `ahb_locked_test` (strict) | `HMASTLOCK_IDLE_AFTER`, `BURST_HMASTLOCK_CONST`, scoreboard; test kiểm tra có transfer khoá, có IDLE được chèn, có BUSY | `cp_lock`, `cx_write_lock` |
| BUSY trong burst | `ahb_random_burst_test` (R), `ahb_multi_slave_test` (R) | `HTRANS_BUSY_*`, `BURST_BUSY_AFTER_LAST`, `IDLE_BUSY_ZERO_WAIT` | `c_busy`; test báo lỗi nếu sequence không sinh BUSY |
| Wait state, pipeline địa chỉ/dữ liệu | `ahb_active_slave_wait_test`, `ahb_random_burst_test#vip` (R) | `ADDR_STABLE`, `CTRL_STABLE`, `HWDATA_STABLE`, `HREADY_TIMEOUT` | `ahb_timing_cg`, `c_wait_state`, `c_pipelined` |
| ERROR response hai chu kỳ | `ahb_err_inj_test`, `ahb_rtl_error_test` | `ERROR_CYCLE1`, `ERROR_CYCLE2_*` | `cp_resp`, `c_error` |
| Nhiều slave: HSEL, HREADYOUT, mux HREADY/HRDATA | `ahb_multi_slave_test` (R), `ahb_multi_ral_test` | checker trên master và từng slave, scoreboard; test kiểm tra cả hai slave đều nhận ghi | — |
| Master vi phạm giao thức (tiêm lỗi qua callback) | `ahb_cb_err_inj_test` | phải phát hiện `ALIGNMENT`, `BURST_HSIZE_CONST`, `ADDR_STABLE`, `BURST_ADDR_SEQ` | danh sách lỗi mong đợi |
| Slave vi phạm giao thức (callback phía slave) | `ahb_slave_cb_err_inj_test` | phải phát hiện `ERROR_CYCLE1`, `NO_X_HRDATA`, `AHB_SCB_RESP`, `SCB_DATA_MISMATCH` | danh sách lỗi mong đợi |
| RAL adapter | `ahb_ral_test`, `ahb_multi_ral_test` | hw_reset, bit_bash, ghi/đọc | — |
| Thư viện sequence (mọi loại burst, ba kích thước, quét địa chỉ) | `ahb_regression_test`, `ahb_addr_sweep_test`; trên Lattice `ahb_feedthrough`: `ahb_addr_sweep_test`, `ahb_rand_test` | self-check của sequence, scoreboard | `cp_burst`, `cp_size` |
| Bus dữ liệu 128 bit | `ahb_multi_slave_test#w128` (R), `ahb_multi_ral_test#w128` | như bản 32 bit | log in độ rộng bus |
| Slave trả lời theo slave sequence | `ahb_slave_seq_test` | `ahb_slave_error_seq` tiêm ERROR → phải phát hiện `AHB_SCB_RESP` | — |
| Reset giữa lưu lượng | `ahb_reset_test` (R) | như APB; các beat SEQ còn lại của burst bị cắt không được phát sau reset | `RESET_VALUES_*` |
| Từng rule của checker | `ahb_checker_selftest` | 44/44 rule | — |

## 4. AXI4 / AXI4-Lite (IHI 0022)

| Tính năng | Test | Phát hiện lỗi | Coverage / xác nhận |
|---|---|---|---|
| FIXED / INCR / WRAP với nhiều độ dài (INCR tới 64 beat) và kích thước beat | `axi_mixed_burst_test`, `axi_random_test` (R) | `WLAST_*`, `RLAST_*`, scoreboard theo byte | `cx_burst_len`, `cx_burst_size`, `c_wrap_burst`, `c_fixed_burst` |
| Thuộc tính `AxQOS`, `AxREGION`, `AxCACHE`, `AxPROT` | `axi_random_test` (R, `random_attr`) | `NO_X_*_ATTR`, `*_CACHE_RSVD`, `*_STABLE_*` | `cg_axi_attr` |
| WRAP sát đỉnh không gian địa chỉ (0xFFFF_F000–0xFFFF_FFFF) | `axi_random_top_test` (R) | scoreboard (địa chỉ beat tính bằng offset, không tràn 32 bit) | `cp_page` |
| Truyền không căn chỉnh, hẹp, WSTRB | `axi_unaligned_narrow_test`, `axi_random_test` (R) | `WSTRB_ACTIVE_LANES`, scoreboard | `cg_unaligned_transfers`, `c_narrow_write` |
| Handshake, back-pressure, độ ổn định khi VALID chờ READY | `axi_random_test#vip` (R), `axi_sanity_test#vip` | `*_STABLE_*`, `*_TIMEOUT` | `c_*_backpressure`, `cg_axi_timing` |
| Nhiều outstanding transaction, giới hạn `max_outstanding_wr/rd` | `axi_vip_outstanding_test` (R) | test kiểm tra số outstanding tối đa nằm trong 2..giới hạn | `axi_perf_monitor`, `c_concurrent_rw` |
| Response R và B không theo thứ tự (khác ID) | `axi_vip_ooo_test`, `axi_vip_outstanding_test` (R), `axi_ooo_test` | `BID_MATCH`, `RID_MATCH`, scoreboard theo ID | test yêu cầu có ít nhất một B và một R trả về không theo thứ tự |
| Exclusive access | `axi_exclusive_test`, `axi_vip_exclusive_test` | `EXCL_*`, `*_EXOKAY_MATCH` | `cx_type_lock`, `c_exclusive` |
| Slave trả SLVERR và làm hỏng RDATA | `axi_vip_err_resp_test` | scoreboard phải báo `SCB_RESP`, `SCB_FAIL` (lỗi mong đợi) | `cp_resp`, `cx_lock_resp`, `c_slverr` |
| Slave vi phạm giao thức (callback phía slave) | `axi_vip_slave_cb_err_inj_test` | phải phát hiện `BRESP_EXOKAY_MATCH`, `NO_X_RDATA`, `SCB_RESP`, `SCB_FAIL` | danh sách lỗi mong đợi |
| Master phát WLAST sớm (tiêm lỗi qua callback) | `axi_err_inj_test` | phải phát hiện `WLAST_POSITION` | danh sách lỗi mong đợi |
| AXI4-Lite | `axi_lite_test` (giao dịch Lite trên môi trường AXI4), `axi_vip_lite_test` (môi trường AXI4-Lite, OKAY/SLVERR/DECERR, mọi `AxPROT`, strobe đủ/thưa/rỗng) | `LITE_*`, `SCB_RESP` (lỗi mong đợi) | `cg_axi_lite` |
| Master chờ VALID rồi mới bật READY (A3.2.1) | `axi_stress_test` và các test dựng sẵn dựa trên nó (`ready_after_valid_pct`) | slave có VALID phụ thuộc READY treo: `B_RESP_TIMEOUT`, `R_RESP_TIMEOUT`, `*_TIMEOUT` | — |
| Dữ liệu ghi đến sau địa chỉ (A3.3.1) | `axi_stress_test` và các test dựng sẵn dựa trên nó (`w_after_aw_pct`) | slave hoặc bridge chỉ đúng khi `W` đến cùng lúc hoặc trước `AW`: scoreboard, `*_TIMEOUT` | — |
| Tìm bug trong RTL lỗi | `axi_buggy_ram_test` (`+AXI_DUT=BUGGY`) | lỗi mong đợi | — |
| RAL adapter | `axi_vip_ral_test`; `axi_vip_ral_corrupt_test` (slave làm hỏng RDATA, phải phát hiện) | hw_reset, bit_bash, ghi/đọc | — |
| Thư viện sequence (ghi/đọc tự so sánh, INCR/WRAP, narrow, ngẫu nhiên) | `axi_regression_test` (trên `axi_ram` và trên slave VIP) | self-check của sequence, scoreboard | — |
| Bus dữ liệu 128 bit | `axi_random_test#w128` (R), `axi_random_top_test#w128` (R), `axi_vip_ral_test#w128`, `axi_vip_ral_corrupt_test#w128` | như bản 32 bit | log in độ rộng bus |
| Slave trả lời theo slave sequence (độ trễ, SLVERR, DECERR, cả với truy cập độc quyền) | `axi_vip_slave_seq_test` | `axi_slave_error_seq` tiêm lỗi → phải phát hiện `SCB_RESP` | `cx_lock_resp` |
| Reset giữa lưu lượng | `axi_vip_reset_test` (R) | mọi outstanding transaction được trả về sequence với `aborted = 1`; lần ghi bị cắt ngang làm byte thành chưa xác định; scoreboard kiểm tra ghi/đọc sau reset | `AXI_ERR*_VALID_RESET` |
| Từng rule của checker | `axi_checker_selftest` | 134 tên quy tắc (133 quy tắc thủ tục và `NO_X_VALID` của SVA) | — |

## 5. Hệ thống AXI→AHB→APB

| Tính năng | Test | Phát hiện lỗi |
|---|---|---|
| Đường dữ liệu end-to-end qua hai bridge | `amba_system_test` | checker trên cả ba bus, scoreboard end-to-end |
| Lỗi chèn sau bridge (PSTRB, PWDATA) | `amba_fault_test#pstrb`, `#pwdata` | `SYS_SLV_RDATA` |
| Lỗi của bridge AXI→AHB (KasuganoSoraaa): burst gặp wait state, lỗi thành EXOKAY, WSTRB thưa | `amba_bridge_burst_test`, `amba_bridge_resp_test`, `amba_bridge_wstrb_test` | `B_RESP_TIMEOUT` + `SYS_WR_SPURIOUS`; `BRESP/RRESP_EXOKAY_MATCH` + `SYS_ERR_LOST`; `SYS_WR_SPURIOUS` |
| Hệ nhiều master, nhiều slave qua crossbar AXI, interconnect AHB, bridge và bộ ghép APB; truy cập ngoài map | `amba_soc_test`, `amba_soc_wait_test` (4 seed) | checker trên mọi bus, scoreboard hệ thống theo address map (`SYS_*`) |
| Hiệu năng toàn hệ: băng thông, latency, độ bận, chu kỳ kẹt ở mọi bus, điểm nghẽn | `amba_soc_perf_test`, `amba_xil_soc_perf_test`; `amba_soc_sweep_test`, `amba_xil_soc_sweep_test` (thay một yếu tố, `scripts/perf_stats.py`) | báo cáo `amba_sys_perf`, CSV; scoreboard hệ thống |
| Độ chính xác của bộ đo hiệu năng | `apb_vip_perf_check_test`, `ahb_perf_check_test`, `axi_vip_perf_check_test` (đáp án giải tích); `scripts/perf_validation.py` (đối chiếu với phép đo trên VCD) | test báo `PERF_CHECK` khi bộ đếm khác giá trị tính; script báo `DIFF` |
| Bridge AXI→AHB đặt sau interconnect AHB | `amba_soc_bridge_test` | `B_RESP_TIMEOUT`, `SYS_WR_SPURIOUS` |
| Hệ SoC dùng IP Xilinx (RTL): crossbar, register slice, data FIFO, MMU, ba bridge; DECERR của crossbar/MMU; so sánh hiệu năng với hệ mã nguồn mở | `amba_xil_soc_test`, `amba_xil_soc_wait_test` (4 seed), `amba_xil_soc_perf_test` | checker trên mọi bus, scoreboard hệ thống, báo cáo `amba_sys_perf` |
| 8 IP AMBA của Xilinx Vivado ở dạng RTL | `vivado_ip/*/sim` (53 test): `vivado_axi_*_test`, `vivado_mmu_decerr_test`, `vivado_xbar_decerr_test`, `vivado_dwidth_narrow_test`, `vivado_axi2apb_*`, `vivado_axi2ahb_*`, `vivado_ahb2axi_*` | scoreboard AXI hai phía, self-check của sequence; `vivado_axi2ahb_narrow_test`, `vivado_ahb2axi_narrow_test` khai báo giới hạn của cấu hình IP (không hỗ trợ transfer hẹp) |
| Lỗi chèn trong hệ SoC (AWADDR, HRDATA, PSEL) | `amba_soc_fault_test#awaddr`, `#hrdata`, `#psel` | `SYS_ROUTE` + `SYS_WR_LOST`; `SYS_RDATA`; `APB_PSEL_ONEHOT` + `SYS_ROUTE` |

## 6. Mô hình coverage

| VIP | Covergroup | Cover property (trong interface) |
|---|---|---|
| APB | `apb_transfer_cg` (hướng, phản hồi, căn lề, dữ liệu ghi, khoảng rỗi, wait state, các cross), `apb4_cg` (loại PSTRB, PPROT; chỉ APB4), `apb_back2back_cg` — 100% | `c_write`, `c_read`, `c_wait_state`, `c_slverr`, `c_sparse_wr`, `c_back2back` |
| AHB | `ahb_transfer_cg` (HTRANS, hướng, HBURST, HSIZE, HRESP, HMASTLOCK, dữ liệu, các cross), `ahb_timing_cg` (wait state, IDLE trước NONSEQ, BUSY trước SEQ), `ahb_back2back_cg` — 100% | `c_write`, `c_read`, `c_seq_beat`, `c_wait_state`, `c_error`, `c_narrow`, `c_pipelined`, `c_busy` |
| AXI | `cg_axi_trans`, `cg_axi_addr`, `cg_axi_timing`, `cg_axi_attr`, `cg_unaligned_transfers`, `cg_axi_lite` (chế độ AXI4-Lite toàn môi trường, phủ bởi `axi_vip_lite_test`) — 100% | `c_aw/w/b/r_backpressure`, `c_wrap_burst`, `c_fixed_burst`, `c_narrow_write`, `c_exclusive`, `c_slverr`, `c_concurrent_rw` |

Covergroup được tạo theo cấu hình bus và loại trừ các tổ hợp đặc tả cấm. Mỗi lần chạy, regression lưu UCDB của từng test vào `<vip>/sim/ucdb/`, gộp functional coverage của các test 32 bit theo từng VIP vào `regression/results/func_cov_<vip>.txt` (và `_bins.txt`), và gộp coverage RTL của các benchmark vào `regression/results/rtl_master.ucdb`.

## 7. Phần chưa nằm trong kế hoạch

- AHB5 đầy đủ (HEXCL, HNONSEC, HMASTER), AXI5, ACE/CHI chưa được hỗ trợ nên không có test.
- APB giữ độ rộng 32 bit theo IHI 0024. Bản build 128 bit chỉ áp dụng cho AHB và AXI. Độ rộng được chọn lúc biên dịch, vì handle `virtual interface` chỉ gắn được với một bộ tham số.
- Độ bao phủ 100% là của các tình huống mà mô hình định nghĩa. Tài liệu không khẳng định đã bao phủ toàn bộ đặc tả.
