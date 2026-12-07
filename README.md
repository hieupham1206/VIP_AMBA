# Bộ Verification IP cho AMBA APB, AHB và AXI4

## 1. GIỚI THIỆU CHUNG

**AMBA Verification IP (VIP)** là bộ kiểm chứng viết bằng **SystemVerilog** trên nền **UVM 1.1d**, cho ba giao thức ARM AMBA:
- **AXI4 / AXI4-Lite**: 5 kênh độc lập, đọc–ghi đồng thời, giới hạn số outstanding transaction của master (`max_outstanding_wr/rd`), response R và B out-of-order và đan xen dữ liệu đọc (active slave), FIXED/INCR/WRAP, narrow/unaligned, exclusive access.
- **AHB** (AHB-Lite của AMBA 3, IHI 0033A, dùng cùng APB4 và AXI4 trong các hệ AMBA 4): master pipeline 2 tầng, 8 kiểu burst có chu kỳ BUSY, wait state, response ERROR 2 chu kỳ (huỷ / phát lại / kết thúc burst đúng chuẩn), locked transfer `HMASTLOCK`, `HSEL`/`HREADYOUT` và testbench nhiều slave.
- **APB4 / APB3**: `PSTRB`, `PPROT`, `PREADY`, `PSLVERR`.
- AHB và AXI hỗ trợ bus dữ liệu rộng (chọn lúc biên dịch; regression chạy 32 và 128 bit). Cả ba VIP có adapter **UVM RAL** (mirror cập nhật từ monitor qua `uvm_reg_predictor`), callback tiêm vi phạm ở cả master và slave, và mô hình độ bao phủ chức năng theo cấu hình bus (100% khi gộp regression).
- **Tái sử dụng**: thư viện sequence ba tầng (thao tác, kịch bản, slave) khởi chạy bằng `uvm_do_with` / `randomize() with`; `<p>_base_test` có helper `write_reg` / `read_reg` / `check_reg`, hook `configure_env()` và `create_regmodel()`; bộ test dựng sẵn (`<p>_regression_test`, quét địa chỉ, ngẫu nhiên) chạy trên mọi testbench có slave dạng bộ nhớ; `<p>_tb_harness` lo clock, reset, `config_db` và `run_test()` (luận văn mục 3.1.2).
- Ba VIP dùng **cùng một kiến trúc**: `<p>_agent_cfg` / `<p>_env_cfg`, một monitor dùng chung cho master và slave, driver và monitor qua clocking block, xử lý reset giữa mô phỏng, slave chủ động điều khiển được bằng cấu hình hoặc slave sequence, cùng tên thành phần trong env (luận văn mục 3.1.1).
- **Môi trường hệ thống AMBA** (`amba_sys_env`): khai báo các cổng (AXI/AHB/APB, master/slave/bus trung gian) và address map, môi trường tự dựng agent, checker, SVA, coverage cho từng cổng và scoreboard end-to-end đối chiếu theo byte giữa mọi master và slave qua address map. Đánh giá trên chuỗi bridge AXI→AHB→APB, trên một hệ SoC gồm 2 master AXI và 1 master AHB, crossbar AXI (Forencich), interconnect AHB 2×2 (Lattice), 2 bridge, `apb_mux` (Roa Logic) và 4 slave, và trên một hệ SoC chỉ gồm IP Xilinx Vivado.

---

## 2. TÍNH NĂNG KỸ THUẬT

### 2.1 Kiểm tra giao thức
- **206 quy tắc procedural checker**: APB 29 (ARM IHI 0024C), AHB 44 (IHI 0033A), AXI 133 (IHI 0022E); quy tắc khuyến nghị báo cảnh báo (`+VIP_STRICT` để báo lỗi). Ma trận 118 yêu cầu rút từ ba đặc tả: VIP kiểm tra 90 trong 95 yêu cầu quan sát được tại giao diện ([`doc/Spec_Requirement_Matrix.md`](doc/Spec_Requirement_Matrix.md)).
- **42 SVA concurrent assertion + 24 `cover property`** trong `apb_if` / `ahb_if` / `axi_if`, cùng tên quy tắc với checker, báo lỗi qua UVM kèm đường dẫn instance (tắt bằng `+define+VIP_NO_SVA`).
- Scoreboard từng giao thức kiểm tra dữ liệu theo byte và **response** (SLVERR/DECERR/ERROR bất ngờ).
- Hệ AMBA: scoreboard hệ thống theo address map (11 quy tắc `SYS_*`), không cần mô hình của interconnect hay bridge.

### 2.1a Đo hiệu năng hệ thống
- Mỗi cổng của hệ AMBA (master, slave và bus trung gian) có thể bật bộ đo hiệu năng (`amba_port_cfg.perf`); ba VIP dùng chung định nghĩa số đo `common/vip_perf_stats.svh`: byte, latency, độ bận, chu kỳ kẹt, chuỗi kẹt dài nhất, số outstanding transaction, histogram latency, băng thông theo cửa sổ.
- `amba_sys_perf` lập báo cáo toàn hệ: MB/s ghi/đọc, util%, stall%, latency của mọi bus, đánh dấu `HOT`/`STALL`, chỉ ra bus bận nhất, kẹt nhất, latency cao nhất, băng thông theo vùng address map; `+AMBA_PERF_CSV` xuất CSV (một dòng mỗi bus và timeline). Ví dụ `amba_soc_perf_test` chỉ ra bridge AHB→APB là điểm nghẽn của đường DMA: mỗi transfer nằm 10 chu kỳ trong bộ đồng bộ hai miền clock của bridge.
- Kiểm định bộ đo: `+VIP_PERF_RAW` in các bộ đếm thô; `scripts/perf_validation.py` tính lại chúng từ wave mô phỏng (file VCD) bằng một phép đo tham chiếu độc lập (`scripts/perf_reference.py`), và các test `*_perf_check_test` so với đáp án giải tích ở 0/1/3 chu kỳ chờ.
- Thí nghiệm hiệu năng hệ thống: `amba_soc_sweep_test` (`+SOC_STREAMS`, `+SOC_MEM_DELAY`, `+SOC_APB_WAIT`, tham số `XBAR_S_THREADS`, `XBAR_M_ISSUE`, `BRIDGE_SYNC_DEPTH` của testbench), `amba_xil_soc_sweep_test` (`+XIL_CPU_TARGET=mem|ahb`) và `scripts/perf_stats.py` (10 seed, thay đổi một yếu tố; tham số RTL qua `vopt -G`).

### 2.2 Test phát hiện lỗi có khai báo
Cơ chế **expected-error** (`common/vip_expect_catcher.svh`): test khai báo các lỗi bắt buộc phải phát hiện (`+VIP_EXPECT=...`); test chỉ PASS khi tất cả được phát hiện và không có lỗi ngoài dự kiến. Một quy tắc mà thiết kế đã biết là vi phạm có thể được miễn trong các test thường (`+VIP_WAIVE=...`, báo thành cảnh báo `VIP_WAIVED`), còn vi phạm được giữ lại trong một test riêng có lỗi mong đợi. Có testbench golden/buggy cho cả ba giao thức, cùng các lỗi tiêm vào đường nối của hệ AMBA (`+AMBA_FAULT=...`, `+SOC_FAULT=...`). `scripts/fault_injection.py` chèn lỗi đơn điểm vào RTL của bên thứ ba để đánh giá khả năng phát hiện lỗi.

### 2.3 Benchmark
- **22 thiết kế RTL mã nguồn mở trong 24 suite** (`rtl_demo/`): Alex Forencich, Roa Logic, Efabless/Mohamed Shalan, ZipCPU, Ilario Coppola, qubitroics, KasuganoSoraaa, cùng 4 suite cài lỗi dùng làm test case (3 thiết kế của bên thứ ba được cài lỗi và một RAM AXI4 có lỗi cài sẵn).
- **Lattice Radiant IP** (5) và **Xilinx Vivado IP** (8, mô phỏng ở dạng RTL: register slice, data FIFO, MMU, dwidth converter, crossbar, bridge AXI→APB, AXI→AHB, AHB→AXI).

### 2.4 Kết quả regression
| Nhóm | Test | PASS |
|:---|:---:|:---:|
| VIP độc lập APB / AHB / AXI (bus 32 bit, test ngẫu nhiên và reset × 4 seed) | 22 / 33 / 47 | 102 |
| VIP AHB / AXI, bus 128 bit | 5 / 10 | 15 |
| Hệ AMBA (chuỗi bridge, hai hệ SoC × 4 seed) | 28 | 28 |
| RTL mã nguồn mở (24 suite) | 131 | 131 |
| Lattice / Vivado IP | 32 / 53 | 85 |
| Selftest checker (APB, AHB, AXI) | 3 | 3 |
| **Tổng** | **364** | **364** |

74 lần chạy phát hiện lỗi, tiêm lỗi và selftest checker đều phát hiện đủ lỗi đã khai báo; mỗi quy tắc checker có một kịch bản vi phạm trong selftest. Độ bao phủ chức năng của VIP (gộp theo từng VIP): APB, AHB, AXI4 đều **100%**. Coverage RTL của benchmark (55 design unit): statement **89,1%**, branch **81,6%**, FSM state **88,9%**, transition **64,8%**. 13 thiết kế của bên thứ ba chỉ có giao tiếp AMBA: 12 thiết kế đạt **100%** statement và branch sau khi loại trừ mã không thể đạt tới (`cov_exclude.do` của từng suite). IP của Lattice và Xilinx: riêng các test dựng sẵn của VIP đạt trên 90% statement sau loại trừ ở 9 trên 10 IP có logic xử lý; 8 IP đạt 100% statement khi thêm vài test riêng. Chèn 20 lỗi đơn điểm vào RTL của 6 thiết kế của bên thứ ba: VIP phát hiện **cả 20** (`scripts/fault_injection.py`, kết quả trong `regression/fault_injection/`). Bộ đo hiệu năng trùng khớp với phép đo tham chiếu trên wave mô phỏng ở 81 phép đo bus và với giá trị tính theo công thức ở 80 phép so sánh (`regression/perfval/`). Chi tiết: `regression/results/` và hướng dẫn sử dụng.

---

## 3. CẤU TRÚC THƯ MỤC

```text
vip_amba/
├── apb/, ahb/, axi/        # 3 VIP độc lập: sv/ (VIP, harness), tb/ (testbench top), tests/ (base test, test dựng sẵn, test), sim/ (script), rtl/ (DUT golden/buggy)
├── amba/                   # Môi trường hệ thống: sv/ (cfg cổng + address map, adapter, scoreboard, perf, env, vseq, base test), rtl/ (APB memory của testbench), tb/ + tests/ (chuỗi bridge, hai hệ SoC; RTL bridge/interconnect của bên thứ ba)
├── common/                 # vip_expect_catcher.svh, vip_perf_stats.svh (dùng chung cho ba package), vip_test_reg_block.svh (RAL mẫu)
├── rtl_demo/               # 22 thiết kế RTL (24 suite) + sim/<suite>/ (testbench, test, run_*.bat)
├── lattice_ip/, vivado_ip/ # IP thương mại: testbench và test (vivado_ip/xilinx_rtl/compile_xilinx_rtl.do: compile RTL mô phỏng của 8 IP Xilinx)
├── scripts/                # run_full_regression.ps1, run_regression.sh (Linux, suite VIP), clean_generated.ps1 (xoá kết quả mô phỏng),
│                           # fault_injection.py, perf_reference.py, perf_validation.py, perf_stats.py, sim_cost.py
├── regression/results/     # summary.txt, results.csv, rtl_cov_*.txt, func_cov_<vip>.txt (log/UCDB sinh lại khi chạy)
├── regression/fault_injection/ # kết quả chèn lỗi vào RTL (results.csv, summary.txt)
├── regression/perfval/, perfstats/, simcost/  # kiểm định bộ đo hiệu năng, thí nghiệm nhiều seed, chi phí mô phỏng
└── doc/                    # AMBA_VIP_User_Guide.md (hướng dẫn sử dụng), Verification_Plan.md, Test_Sequence_Map.md,
                            # Spec_Requirement_Matrix.md (ma trận yêu cầu của đặc tả)
```

---

## 4. CHẠY MÔ PHỎNG

Yêu cầu: QuestaSim/ModelSim 64-bit có UVM.

```cmd
REM Toàn bộ regression (khoảng 1,5 giờ), kết quả trong regression\results\
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1
REM Chỉ một số nhóm
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1 -Only apb,ahb,axi,amba
REM Test ngẫu nhiên chạy với mọi seed của -Seeds (mặc định 12345,1,2,3); bus 128 bit: suite ahb_w128, axi_w128
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1 -Only ahb_w128,axi_w128 -Seeds 12345,7,8,9

REM Từng phân hệ
cd apb\sim  & run_questa.bat apb_sanity_test
cd ahb\sim  & run.bat ahb_sanity_test
cd axi\sim  & run_questa.bat axi_sanity_test
cd axi\sim  & run_questa.bat axi_vip_ooo_test work.tb_vip
cd amba\sim & run_questa.bat amba_system_test
cd amba\sim & run_questa.bat amba_soc_test amba_soc_tb
cd amba\sim & run_questa.bat amba_soc_perf_test amba_soc_tb
cd amba\sim & run_questa.bat amba_xil_soc_perf_test amba_xil_soc_tb
cd vivado_ip\axi_crossbar_0\sim & run_questa.bat
```

Plusarg hữu ích: `+AXI_DUT=BUGGY`, `+APB_DUT=BUGGY`, `+AHB_DUT=BUGGY`, `+VIP_SLAVE_ACTIVE`, `+VIP_EXPECT=<rule,...>`, `+AMBA_FAULT=PSTRB|PWDATA`, `+SOC_FAULT=AWADDR|HRDATA|PSEL`, `+AMBA_NUM_TRANS=<n>`, `+AMBA_PERF_CSV`, `+VIP_PERF_RAW`, `+VIP_NO_CHECKER|SCOREBOARD|COVERAGE|PERF` (tắt một thành phần của env).

---

## 5. BẢN QUYỀN VÀ THAM KHẢO

- Dự án phục vụ nghiên cứu và Luận văn Thạc sĩ ngành Kỹ thuật Điện tử.
- Kho này không kèm mã do công cụ của nhà cung cấp sinh ra: RTL mô phỏng của các IP Xilinx (`vivado_ip/xilinx_rtl/<ip>/`) và netlist của các IP Lattice (`lattice_ip/<ip>/rtl/`). Để chạy các suite này, sinh lại IP bằng Vivado (export_simulation) và Lattice Radiant (IPGEN) với cùng tên rồi đặt vào các thư mục trên; các VIP, hai hệ SoC mã nguồn mở và 22 thiết kế trong `rtl_demo/` chạy được ngay.
- RTL bên thứ ba tuân theo giấy phép gốc (MIT, Apache 2.0, giấy phép Roa Logic; một số tệp không kèm giấy phép) — xem `rtl_demo/SOURCES.md`.
- Tài liệu: hướng dẫn sử dụng [`doc/AMBA_VIP_User_Guide.md`](./doc/AMBA_VIP_User_Guide.md), verification plan [`doc/Verification_Plan.md`](./doc/Verification_Plan.md).
