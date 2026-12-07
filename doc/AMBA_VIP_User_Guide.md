# AMBA Verification IP — User Guide

> **Version**: 2.0 — Multi-Bus Fabric Architecture  
> **Last Updated**: April 2026  
> **Supported Protocols**: hệ AMBA 4: APB4, AHB (AHB-Lite, IHI 0033A), AXI4 / AXI4-Lite  
> **Methodology**: UVM 1.1d+ (SystemVerilog)

---

## 1. Tổng quan

**AMBA VIP** là bộ Verification IP hoàn chỉnh cho ba giao thức Bus tiêu chuẩn ARM AMBA:
- **APB4** (Advanced Peripheral Bus)
- **AHB** (Advanced High-performance Bus)
- **AXI4** (Advanced eXtensible Interface)

Bộ VIP cho phép:
- **Mô phỏng** hành vi Master và Slave (ACTIVE mode)
- **Giám sát** tín hiệu Bus (PASSIVE mode)
- **Kiểm tra** tuân thủ giao thức specification (Protocol Checker)
- **Thu thập** Functional Coverage
- **So sánh** dữ liệu tự động (Scoreboard)
- **Kiểm chứng hệ thống** nhiều master và slave của cả ba giao thức nối bằng interconnect và cầu nối RTL: khai báo cổng và address map, môi trường tự dựng agent, checker, coverage và scoreboard end-to-end (mba_sys_env)

---

## 2. Cấu trúc thư mục

```
vip_amba/
├── apb/, ahb/, axi/           # Ba VIP độc lập, cùng một cấu trúc (<p> = apb | ahb | axi)
│   ├── sv/
│   │   ├── <p>_if.sv         # Interface: tín hiệu (wire), clocking block master_cb/slave_cb/monitor_cb, SVA
│   │   ├── <p>_pkg.sv        # Package (cùng thứ tự include ở ba VIP)
│   │   ├── <p>_types.sv      # Enum: direction, resp, inject, ...; giới hạn độ rộng
│   │   ├── <p>_agent_cfg.sv  # Cấu hình một agent (master hoặc slave) + checker của bus đó
│   │   ├── <p>_env_cfg.sv    # Cấu hình env: topology, has_*, expect_okay_resp, configure()
│   │   ├── <p>_seq_item.sv   # Transaction
│   │   ├── <p>_reg_adapter.sv# Adapter RAL
│   │   ├── master/           # <p>_master_driver(_cb), _sequencer, _agent
│   │   ├── slave/            # <p>_slave_driver (slave chủ động), _sequencer, _agent
│   │   ├── monitor/          # <p>_monitor (dùng chung cho hai agent)
│   │   ├── env/              # <p>_env, <p>_virtual_sequencer
│   │   ├── seq_lib/          # <p>_base_seq, sequence master, <p>_slave_response_seq / _error_seq, vseq
│   │   ├── checks/           # <p>_protocol_checker
│   │   ├── coverage/         # <p>_coverage
│   │   ├── scoreboard/       # <p>_scoreboard
│   │   └── perf/             # <p>_perf_monitor
│   ├── tb/, tests/           # Testbench top và test
│   ├── rtl/ (AHB)            # Slave golden/buggy (APB: apb/tb/, AXI: axi/tb/)
│   └── sim/                  # Script mô phỏng
│
└── amba/                     # AMBA system VIP: hệ nhiều master/slave của cả ba giao thức
    ├── amba_pkg.sv            # Package (import apb_pkg, ahb_pkg, axi_pkg)
    ├── sv/
    │   ├── amba_sys_cfg.sv        # Mô tả hệ: cổng (giao thức, vai trò, vif) và address map
    │   ├── amba_sys_adapters.sv   # Item của monitor -> giao dịch trung lập theo byte
    │   ├── amba_sys_scoreboard.sv # Scoreboard end-to-end theo address map
    │   ├── amba_sys_env.sv        # Env hệ thống (một <p>_env cho mỗi cổng) + virtual sequencer
    │   ├── amba_sys_vseq_lib.sv   # Thao tác theo giao thức, traffic song song mọi master
    │   ├── amba_sys_perf.sv       # Báo cáo hiệu năng toàn hệ (mọi bus, điểm nghẽn, CSV)
    │   └── amba_sys_base_test.sv  # Base test (hook build_system())
    ├── rtl/                   # apb_mem_slave (mô hình bộ nhớ APB của testbench)
    ├── tests/                 # amba_system_test.sv (chuỗi cầu nối), amba_soc_tests.sv (SoC demo)
    ├── tb/                    # amba_tb_top.sv (chuỗi cầu nối), amba_soc_tb.sv (SoC demo), amba_xil_soc_tb.sv (SoC IP Xilinx),
    │                          # axi2ahb_kasugano_wrap.sv (chuyển đổi độ rộng 32/64 bit cho cầu nối Kasugano)
    └── sim/                   # filelist.f, run_questa.bat [test] [top]
```

---

## 3. Kiến trúc UVM

### 3.1 Kiến trúc một VIP đơn lẻ (APB / AHB / AXI)

Ba VIP có cùng kiến trúc và cùng tên thành phần (luận văn, mục 3.1.1):

```
┌─── env ──────────────────────────────────────────┐
│                                                   │
│  master_agt[0..N]   slave_agt[0..M]              │
│  ┌──────────┐       ┌──────────┐                 │
│  │ Driver   │       │ Driver   │  (khi ACTIVE)   │
│  │ Monitor  │──┐    │ Monitor  │──┐ (<p>_monitor)│
│  │ Sequencer│  │    │ Sequencer│  │              │
│  └──────────┘  │    └──────────┘  │              │
│                │                  │              │
│  ┌─────────────▼──────────────────▼────────┐     │
│  │ scoreboard (master_export, slave_export)  │    │
│  └──────────────────────────────────────────┘     │
│                                                   │
│  ┌────────────────┐  ┌─────────────────────┐     │
│  │ protocol_      │  │ coverage            │     │
│  │ checker[0..N]  │  │ perf_mon            │     │
│  └────────────────┘  └─────────────────────┘     │
│                                                   │
│  ┌─────────────────────────────────────────┐     │
│  │ vsqr (virtual sequencer)                 │     │
│  │   master_sqr[]  slave_sqr[]             │     │
│  └─────────────────────────────────────────┘     │
└───────────────────────────────────────────────────┘
```

### 3.2 Kiến trúc môi trường hệ thống AMBA

Hệ thống được mô tả bằng `amba_sys_cfg`: danh sách **cổng** (mỗi cổng là một bus mà VIP nối vào) và **address map**. `amba_sys_env` tự dựng mọi thứ từ mô tả đó:

```
┌─── amba_sys_env ─────────────────────────────────────────────────────────┐
│  một <p>_env cho mỗi cổng (1 agent + checker + SVA + coverage + perf)     │
│   cpu0_env (AXI master)  dma_env (AHB master)  ...  ahb_br_env (MONITOR)  │
│        │ monitor.ap            │                       (chỉ checker/cov)  │
│        ▼                       ▼                                           │
│   amba_axi_adapter      amba_ahb_adapter      amba_apb_adapter            │
│        └────────────┬──────────┴──────────────┬───┘                       │
│                     ▼  amba_sys_txn (byte, giá trị, lỗi)                   │
│              amba_sys_scoreboard  ◄── address map của amba_sys_cfg         │
│                                                                            │
│   vsqr: axi_sqr[p] / ahb_sqr[p] / apb_sqr[p] (theo chỉ số cổng)            │
│   perf: amba_sys_perf (số đo hiệu năng của mọi cổng, điểm nghẽn, CSV)      │
└────────────────────────────────────────────────────────────────────────────┘
```

| Vai trò cổng | Agent | Vào scoreboard |
|:---|:---|:---|
| `AMBA_MASTER` | master agent (ACTIVE: VIP phát traffic; PASSIVE: master RTL) | có |
| `AMBA_SLAVE` | slave agent (ACTIVE: bộ nhớ VIP; PASSIVE: slave RTL) | có |
| `AMBA_MONITOR` | slave agent thụ động trên bus trung gian (giữa hai cầu nối, sau interconnect) | không (chỉ checker, SVA, coverage) |

Scoreboard của từng giao thức tắt (`has_scoreboard = 0`); dữ liệu được kiểm end-to-end.

---

## 4. Hướng dẫn sử dụng

### 4.1 Sử dụng VIP đơn lẻ (Ví dụ: AXI)

Ba VIP dùng cùng một cách làm (thay `axi` bằng `apb` hoặc `ahb`):

#### Bước 1: Testbench Top — interface, DUT và harness

```systemverilog
`include "axi_tb_harness.sv"          // trong axi/sv
module tb_top;
  import uvm_pkg::*;
  import axi_pkg::*;
  `include "my_axi_tests.sv"

  logic aclk, aresetn;
  axi_if vif(aclk, aresetn);
  // clock, reset (+VIP_RESET_AT=<ns>), config_db "vif", run_test(), timeout
  axi_tb_harness harness (.aclk(aclk), .aresetn(aresetn), .bus(vif));

  your_axi_slave_dut u_dut (
    .awaddr (vif.awaddr),
    .awvalid(vif.awvalid),
    .awready(vif.awready),
    // ... các port khác
  );
endmodule
```

Nếu thiết kế là cầu nối hay interconnect và có một slave VIP (bộ nhớ) đặt phía sau, testbench đặt bus đó vào `config_db` với khoá `"axi_slave_if_<i>"` (`"apb_slave_if_<i>"`, `"ahb_slave_if_<i>"`): base test cho slave agent `i` chạy trên bus đó ở chế độ ACTIVE trong mọi test.

#### Bước 2: Test — kế thừa base test của VIP

```systemverilog
class my_axi_base_test extends axi_base_test;
  `uvm_component_utils(my_axi_base_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  // cấu hình agent (tuỳ chọn)
  virtual function void configure_env();
    env_cfg.master_cfg[0].max_outstanding_wr = 4;
  endfunction

  // mô hình thanh ghi của thiết kế (tuỳ chọn): base test tạo adapter và predictor
  virtual function uvm_reg_block create_regmodel();
    return null;
  endfunction
endclass

class my_axi_test extends my_axi_base_test;
  `uvm_component_utils(my_axi_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  task run_phase(uvm_phase phase);
    axi_master_write_read_seq wr_rd = axi_master_write_read_seq::type_id::create("wr_rd");
    phase.raise_objection(this);
    write_reg(32'h1000, 32'hCAFE_0001);              // helper: một word, chờ BRESP
    check_reg(32'h1000, 32'hCAFE_0001);              // helper: đọc và so sánh
    if (!wr_rd.randomize() with { addr == 32'h2000; len == 7; })   // sequence với ràng buộc inline
      `uvm_fatal("TEST", "randomize")
    wr_rd.start(master_sqr());
    phase.drop_objection(this);
  endtask
endclass
```

Các test dựng sẵn của VIP (`axi_smoke_test`, `axi_rand_test`, `axi_regression_test`, `axi_stress_test`; tương tự cho APB và AHB, xem mục 10.1; `axi_stress_test` chạy 400 burst ngẫu nhiên tới 64 beat, 16 ID, có back-pressure `BREADY`/`RREADY` 40% và khoảng trống `WVALID` 20%, các test dẫn xuất chọn `wrap_en`/`fixed_en` theo DUT) chạy được ngay trên testbench này nếu DUT là bộ nhớ, với cửa sổ địa chỉ đặt bằng `+AXI_ADDR_LO=<hex>` / `+AXI_ADDR_HI=<hex>` / `+AXI_NUM_TRANS=<n>`.

Mỗi test dựng sẵn có dạng mixin `<test>_m #(type BASE)`, nên chạy được trên base test riêng của một testbench (base test mô tả topo, bản đồ địa chỉ, môi trường phía sau cầu nối). Đăng ký bằng macro trong file test của testbench:

```systemverilog
`include "axi_generic_tests.sv"
`VIP_TEST_ON(my_dut_stress_test, axi_stress_test_m, my_dut_base_test)
```

Bộ mixin: `<p>_smoke_test_m`, `<p>_rand_test_m`, `<p>_addr_sweep_test_m` (APB/AHB), `<p>_regression_test_m`, `<p>_stress_test_m`, `<p>_error_resp_test_m` (slave chủ động trả 20% lỗi, `expect_okay_resp = 0`), `apb_back2back_test_m`. Knob của base test mà các test dựng sẵn dùng:

| Knob | VIP | Ý nghĩa |
|:---|:---|:---|
| `mem_windows[$]` | AHB, AXI | các cửa sổ bộ nhớ; test ngẫu nhiên rải giao dịch lên mọi cửa sổ (mặc định khối của `addr_lo`) |
| `min_xfer_bytes`, `max_xfer_bytes` | AHB | kích thước transfer được phép (ví dụ `min_xfer_bytes = 4` khi đường phía sau không có byte strobe) |
| `rand_narrow`, `rand_partial_strb`, `rand_wrap`, `rand_fixed` | AXI | cho phép transfer hẹp, ghi một phần word (0 = mọi beat ghi trọn word: đủ kích thước, căn bus, đủ strobe), burst WRAP, burst FIXED; `axi_regression_vseq` trong `axi_stress_test` chỉ chạy khi cả bốn bằng 1 |

Khi testbench có nhiều master chủ động, test ngẫu nhiên chạy đồng thời trên mọi master, mỗi master trong phần riêng của từng cửa sổ (AHB: chia cửa sổ; APB: các khối 64 byte xen kẽ, `part`/`parts` của `apb_master_random_seq`). Các khoá `uvm_config_db#(int unsigned)` (scope `"*"`) được env của cả ba VIP đọc trong `build_phase` và áp cho mọi slave chủ động: `vip_slave_max_delay` (chu kỳ chờ tối đa), `vip_slave_err_pct` (tỷ lệ phản hồi lỗi, đồng thời `expect_okay_resp = 0`), `vip_slave_reorder` (AXI: 1 = phản hồi không theo thứ tự, 2 = thêm xen kẽ dữ liệu đọc; `axi_stress_test` dùng 2 trừ khi base test đặt `rand_interleave = 0`), `vip_slave_wready_bp` (AXI: tỷ lệ beat ghi mà slave giữ `WREADY` thấp một chu kỳ trước đó). Test tải nặng và test phản hồi lỗi đặt các khoá này trước `super.build_phase()`, nên slave của giao thức phía sau một cầu nối cũng nhận chúng.

#### Bước 3: Chạy mô phỏng

```bash
# QuestaSim
vlog -sv -f filelist.f -L mtiUvm -timescale 1ns/1ps
vsim -c work.tb_top +UVM_TESTNAME=my_axi_test -do "run -all; quit"
```

---

### 4.2 Sử dụng môi trường hệ thống AMBA (nhiều master, nhiều slave, nhiều giao thức)

Dùng khi hệ có nhiều master và slave của AXI/AHB/APB nối với nhau qua interconnect và cầu nối RTL. Không cần viết lại agent, monitor hay scoreboard: chỉ khai báo cổng và address map.

#### Bước 1: Testbench — một interface cho mỗi bus, RTL, harness

```systemverilog
axi_if cpu0 (clk, rst_n);   ahb_if dma (clk, rst_n);   axi_if ddr (clk, rst_n);  ...
axi_tb_harness #(.RESET_NS(40)) harness (.aclk(clk), .aresetn(rst_n), .bus(cpu0));
// interconnect, cầu nối, slave RTL ...
initial begin
  uvm_config_db#(virtual axi_if)::set(null, "*", "cpu0_vif", cpu0);   // key = <tên cổng>_vif
  uvm_config_db#(virtual ahb_if)::set(null, "*", "dma_vif",  dma);
  uvm_config_db#(virtual axi_if)::set(null, "*", "ddr_vif",  ddr);
end
```

#### Bước 2: Test — mô tả hệ trong `build_system()`

```systemverilog
class my_soc_test extends amba_sys_base_test;
  `uvm_component_utils(my_soc_test)
  function new(string name = "my_soc_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_system();
    // cổng: tên, vai trò, key config_db ("" = <tên>_vif), ACTIVE/PASSIVE, tham số giao thức
    void'(cfg.add_axi_port("cpu0", AMBA_MASTER));
    void'(cfg.add_ahb_port("dma",  AMBA_MASTER));
    void'(cfg.add_axi_port("ddr",  AMBA_SLAVE, "", UVM_ACTIVE, .id_width(5)));   // bộ nhớ VIP
    void'(cfg.add_apb_port("uart", AMBA_SLAVE, "", UVM_PASSIVE));                // slave RTL
    void'(cfg.add_ahb_port("ahb_br", AMBA_MONITOR));                              // bus trung gian
    // address map (địa chỉ theo góc nhìn master)
    void'(cfg.add_region("ddr",  'h0000_0000, 'h0000_FFFF, "ddr",  .masters("cpu0")));
    void'(cfg.add_region("uart", 'h8000_2000, 'h8000_20FF, "uart", .slave_base('h2000),
                         .check_data(0)));                 // thanh ghi: không so với bộ nhớ tham chiếu
    void'(cfg.add_region("dma_uart", 'h0000_2000, 'h0000_20FF, "uart", .masters("dma"), .check_data(0)));
  endfunction

  virtual function void configure_system();      // tuỳ chọn: chỉnh cấu hình từng cổng
    cfg.port("ddr").axi.slave_cfg[0].max_resp_delay = 4;
    cfg.port("cpu0").streams = 4;                // 4 luồng song song: tới 4 giao dịch đang chờ
  endfunction

endclass
```

Mặc định `run_traffic()` chạy `amba_sys_traffic_vseq`: mọi master ACTIVE phát song song ghi/đọc lại (burst, narrow, WRAP, FIXED; AHB đơn, INCR4/8, INCR, WRAP4; APB có PSTRB thưa) trong các vùng nó tới được, mỗi master một lát cửa sổ riêng của vùng dùng chung, rồi truy cập ngoài map (mong đợi phản hồi lỗi) với các cổng `unmapped_err = 1`. Knob: `+AMBA_NUM_TRANS=<n>`, `+AMBA_DRAIN_NS=<ns>`. Kịch bản riêng: viết virtual sequence kế thừa `amba_sys_base_vseq` (helper `axi_write/axi_read/ahb_write/ahb_read/apb_write/apb_read`, `write_block/read_block`) và override `run_traffic()`.

#### Tham số của cổng và vùng

| Hàm | Tham số |
|:---|:---|
| `add_axi_port(name, role, vif_name="", active=UVM_ACTIVE, id_width=4, protocol=AXI4)` | trả về `amba_port_cfg`; `port.axi` là `axi_env_cfg` đã cấu hình |
| `add_ahb_port(name, role, vif_name="", active=UVM_ACTIVE)` | `port.ahb` là `ahb_env_cfg` |
| `add_apb_port(name, role, vif_name="", active=UVM_ACTIVE, version=APB4)` | `port.apb` là `apb_env_cfg` |
| `add_region(name, lo, hi, slave, masters="", check_data=1, slave_err=0, slave_base=lo)` | `slave_base`: địa chỉ phía slave của `lo`; `slave_err`: slave được mong đợi trả lỗi |
| `amba_port_cfg.unmapped_err` (master, mặc định 1) | truy cập ngoài map của master phải nhận phản hồi lỗi |
| `add_region(..., access_bytes=0, max_beats=0)` | `access_bytes = N`: traffic chỉ phát truy cập đủ N byte, căn theo N (vùng ngoại vi chỉ truy cập theo word); `max_beats = N`: burst dài nhất traffic phát vào vùng |
| `amba_port_cfg.max_beats` (master) | burst dài nhất traffic phát (AXI4-Lite, APB: 1) |
| `amba_port_cfg.num_trans` (master) | số thao tác của traffic (-1: `amba_sys_cfg.num_trans`; 0: master không phát) |
| `amba_port_cfg.streams` (master) | số luồng traffic song song (giao dịch đang chờ), mỗi luồng một lát cửa sổ riêng |
| `amba_port_cfg.perf` (mọi cổng, mặc định 1) | bộ đo hiệu năng trên bus của cổng (kể cả bus trung gian) |

Ví dụ đầy đủ: `amba/tests/amba_soc_tests.sv` và `amba/tb/amba_soc_tb.sv` (mục 10.1).

---

## 5. Protocol Checkers

Các protocol checker là `uvm_component`, lấy mẫu bus qua `monitor_cb` của interface, mỗi checker một bus, cấu hình bằng `<p>_agent_cfg` của bus đó. Tổng cộng có **206 quy tắc procedural**: APB 29, AHB 44, AXI 133. Đi kèm là **42 SVA assertion** trong các interface (APB 15, AHB 11, AXI 16), dùng chung tên quy tắc với checker. Môi trường hệ thống AMBA có thêm quy tắc `APB_PSEL_ONEHOT` cho các bus APB của cùng một bridge (`amba_port_cfg.apb_group`). Mức độ các quy tắc phủ các yêu cầu của ba đặc tả được lập thành ma trận ở [`Spec_Requirement_Matrix.md`](Spec_Requirement_Matrix.md).

**Mức báo lỗi:**

| Mức | Báo cáo | Ví dụ |
|:---|:---|:---|
| Lỗi | `UVM_ERROR` `[RULE] ...` | `WLAST_POSITION`, `ERROR_CYCLE1` |
| Khuyến nghị (12 quy tắc) | `UVM_WARNING`, tối đa 5 thông điệp mỗi quy tắc; thành `UVM_ERROR` ở chế độ strict | `PSLVERR_OUTSIDE_ACCESS`, `HMASTLOCK_IDLE_AFTER`, `WSTRB_IDLE` |
| Liveness (VIP) | `UVM_ERROR` khi quá ngưỡng chờ | `PREADY_TIMEOUT`, `HREADY_TIMEOUT`, `AW_TIMEOUT`, `B_RESP_TIMEOUT` |

**Bật chế độ strict:** chọn một trong ba cách.
- Plusarg `+VIP_STRICT`.
- Trong test: `uvm_config_db#(bit)::set(null, "*", "vip_strict", 1);`.
- Theo từng bus: `apb_agent_cfg.strict_rec`, `ahb_agent_cfg.strict_rec`, `axi_agent_cfg.strict_rec`.

Các test săn lỗi dựa trên quy tắc khuyến nghị bật strict, ví dụ `E_apb_slave_dutt`, `E_apb_uart_patra`, `apb_vip_master_error_test`.

**Selftest:** mỗi chuẩn có một test tạo trực tiếp wave mô phỏng để vi phạm từng quy tắc:
- `apb_checker_selftest` (top `tb_apb_chk_selftest`);
- `ahb_checker_selftest` (top `tb_ahb_chk_selftest`);
- `axi_checker_selftest` (top `tb_axi_chk_selftest`).

Test chỉ PASS khi mọi quy tắc đều báo đúng lỗi của nó.

### 5.1 APB Protocol Checker — 29 quy tắc (ARM IHI 0024C)
Mã nguồn: [`apb/sv/checks/apb_protocol_checker.sv`](../apb/sv/checks/apb_protocol_checker.sv). Mỗi quy tắc có cờ `chk_*` trong `apb_agent_cfg` ([`apb/sv/apb_agent_cfg.sv`](../apb/sv/apb_agent_cfg.sv)).

| # | Nhóm | Quy tắc | Nội dung | Mức |
|:---:|:---|:---|:---|:---:|
| 1 | FSM | `SETUP_TO_ACCESS` | Chu kỳ SETUP (PSEL=1, PENABLE=0) phải được theo sau ngay bởi ACCESS (PSEL=1, PENABLE=1). | Lỗi |
| 2 | FSM | `PENABLE_SETUP_DEASSERT` | ACCESS chỉ được đến sau một chu kỳ SETUP (hoặc ACCESS đang chờ); không có IDLE→ACCESS. | Lỗi |
| 3 | FSM | `TRANSFER_ABORTED` | Khi ACCESS có PREADY=0, PSEL và PENABLE phải giữ HIGH tới khi PREADY=1. | Lỗi |
| 4 | FSM | `PENABLE_ONE_CYCLE` | Sau chu kỳ hoàn tất (PREADY=1), PENABLE phải về LOW; PENABLE không HIGH khi bus IDLE. | Lỗi |
| 5 | FSM | `PSEL_MINIMUM_SETUP` | PSEL phải được giữ suốt transfer: PENABLE không được HIGH khi PSEL LOW. | Lỗi |
| 6 | Ổn định | `PADDR_STABLE_IN_ACCESS` | PADDR giữ nguyên trong ACCESS có chờ. | Lỗi |
| 7 | Ổn định | `PWRITE_STABLE_IN_ACCESS` | PWRITE giữ nguyên trong ACCESS có chờ. | Lỗi |
| 8 | Ổn định | `PWDATA_STABLE_IN_ACCESS` | PWDATA giữ nguyên trong ACCESS ghi có chờ. | Lỗi |
| 9 | Ổn định | `PPROT_STABLE_IN_ACCESS` | PPROT giữ nguyên trong ACCESS có chờ (APB4). | Lỗi |
| 10 | Ổn định | `PSTRB_STABLE_IN_ACCESS` | PSTRB giữ nguyên trong ACCESS có chờ (APB4). | Lỗi |
| 11 | Ổn định | `IDLE_ADDR_HOLD` | Sau transfer, PADDR và PWRITE nên giữ nguyên tới lần truy cập kế tiếp (chỉ trên bus điểm-điểm). | Khuyến nghị |
| 12 | Strobe/lỗi | `PSTRB_READ_ZERO` | PSTRB phải bằng 0 trong transaction đọc (APB4). | Lỗi |
| 13 | Strobe/lỗi | `PADDR_ALIGNMENT` | PADDR nên căn theo độ rộng bus (IHI 0024C không quy định; VIP báo cảnh báo). | Khuyến nghị |
| 14 | Strobe/lỗi | `PSLVERR_OUTSIDE_ACCESS` | PSLVERR nên ở LOW ngoài chu kỳ hoàn tất ACCESS (APB3 và APB4). | Khuyến nghị |
| 15 | Strobe/lỗi | `PSLVERR_BEFORE_PREADY` | PSLVERR nên ở LOW khi PREADY còn LOW (APB3 và APB4). | Khuyến nghị |
| 16 | Strobe/lỗi | `PREADY_TIMEOUT` | PREADY phải lên HIGH trong số chu kỳ cấu hình (mặc định 100). | Liveness (VIP) |
| 17 | Cấu hình | `APB_BUS_WIDTH` | Bus dữ liệu 8, 16 hoặc 32 bit, địa chỉ tối đa 32 bit (kiểm tra cấu hình khi bắt đầu mô phỏng). | Lỗi |
| 18 | Reset | `RESET_VALUES_PSEL` | PSEL ở LOW khi PRESETn LOW. | Lỗi |
| 19 | Reset | `RESET_VALUES_PENABLE` | PENABLE ở LOW khi PRESETn LOW. | Lỗi |
| 20 | X/Z | `NO_X_PSEL` | PSEL không X/Z khi ra khỏi reset. | Lỗi |
| 21 | X/Z | `NO_X_PENABLE` | PENABLE không X/Z khi ra khỏi reset. | Lỗi |
| 22 | X/Z | `NO_X_PADDR` | PADDR không X/Z khi PSEL=1. | Lỗi |
| 23 | X/Z | `NO_X_PWRITE` | PWRITE không X/Z khi PSEL=1. | Lỗi |
| 24 | X/Z | `NO_X_PWDATA` | PWDATA không X/Z trong transaction ghi. | Lỗi |
| 25 | X/Z | `NO_X_PRDATA` | PRDATA không X/Z ở chu kỳ hoàn tất transaction đọc, trừ khi PSLVERR=1 (đọc lỗi được phép trả dữ liệu không hợp lệ, 3.4). | Lỗi |
| 26 | X/Z | `NO_X_PREADY` | PREADY không X/Z trong ACCESS. | Lỗi |
| 27 | X/Z | `NO_X_PSLVERR` | PSLVERR không X/Z ở chu kỳ hoàn tất (APB3 và APB4). | Lỗi |
| 28 | X/Z | `NO_X_PPROT` | PPROT không X/Z khi PSEL=1 (APB4). | Lỗi |
| 29 | X/Z | `NO_X_PSTRB` | PSTRB không X/Z trong transaction ghi (APB4). | Lỗi |

```systemverilog
cfg.pready_timeout      = 200;  // mặc định 100 chu kỳ
cfg.chk_paddr_alignment = 0;    // tắt kiểm tra căn lề (quy tắc khuyến nghị)
cfg.strict_rec          = 1;    // quy tắc khuyến nghị báo lỗi
```

### 5.2 AHB Protocol Checker — 44 quy tắc (ARM IHI 0033A)
Mã nguồn: [`ahb/sv/checks/ahb_protocol_checker.sv`](../ahb/sv/checks/ahb_protocol_checker.sv). Tuỳ chọn trong `ahb_agent_cfg`: `chk_reset_hready`, `chk_no_x_hresp`, `chk_reset_ctrl`, `allow_burst_term` (bus phía slave của interconnect nhiều lớp, nơi burst được phép bị kết thúc sớm), `max_wait_rec` (ngưỡng của `HREADY_MAX_WAIT`, mặc định 16), `strict_rec`.

| # | Nhóm | Quy tắc | Nội dung | Mức |
|:---:|:---|:---|:---|:---:|
| 1 | HTRANS/burst | `HTRANS_IDLE_TO_SEQ` | SEQ không được theo ngay sau IDLE. | Lỗi |
| 2 | HTRANS/burst | `HTRANS_BUSY_TO_NONSEQ_IDLE` | Trong burst độ dài cố định, BUSY phải theo sau bởi SEQ hoặc BUSY. | Lỗi |
| 3 | HTRANS/burst | `BURST_1KB_BOUNDARY` | Burst không vượt ranh giới 1KB (cả INCR không xác định độ dài). | Lỗi |
| 4 | HTRANS/burst | `BURST_LENGTH` | Burst cố định không có nhiều beat hơn HBURST quy định. | Lỗi |
| 5 | HTRANS/burst | `BURST_EARLY_TERM` | Burst cố định không được kết thúc sớm, trừ sau ERROR; tắt trên bus phía slave của interconnect nhiều lớp (`allow_burst_term`). | Lỗi |
| 6 | HTRANS/burst | `HMASTLOCK_IDLE_AFTER` | Sau chuỗi locked nên có một transfer IDLE. | Khuyến nghị |
| 7 | HTRANS/burst | `HTRANS_SEQ_OUTSIDE_BURST` | SEQ chỉ xuất hiện trong burst đang hoạt động (không sau IDLE hay SINGLE). | Lỗi |
| 8 | HTRANS/burst | `HTRANS_BUSY_OUTSIDE_BURST` | BUSY chỉ xuất hiện trong burst đang hoạt động. | Lỗi |
| 9 | HTRANS/burst | `BURST_BUSY_AFTER_LAST` | Không có BUSY sau beat cuối của burst cố định. | Lỗi |
| 10 | HTRANS/burst | `BURST_HSIZE_CONST` | HSIZE không đổi trong một burst. | Lỗi |
| 11 | HTRANS/burst | `BURST_HWRITE_CONST` | HWRITE không đổi trong một burst. | Lỗi |
| 12 | HTRANS/burst | `BURST_HBURST_CONST` | HBURST không đổi trong một burst. | Lỗi |
| 13 | HTRANS/burst | `BURST_HPROT_CONST` | HPROT không đổi trong một burst. | Lỗi |
| 14 | HTRANS/burst | `BURST_HMASTLOCK_CONST` | HMASTLOCK nên không đổi trong một burst (IHI 0033A không quy định; VIP báo cảnh báo). | Khuyến nghị |
| 15 | HTRANS/burst | `BURST_ADDR_SEQ` | Địa chỉ beat SEQ/BUSY bằng địa chỉ beat trước cộng kích thước (quay vòng với WRAP). | Lỗi |
| 16 | Địa chỉ | `ALIGNMENT` | HADDR của transfer NONSEQ/SEQ căn theo HSIZE. | Lỗi |
| 17 | Địa chỉ | `HSIZE_LIMIT` | HSIZE không vượt độ rộng bus dữ liệu. | Lỗi |
| 18 | Địa chỉ | `IDLE_ALIGNMENT` | HADDR của transfer IDLE cũng phải căn theo HSIZE. | Lỗi |
| 19 | Chờ | `HWDATA_STABLE` | HWDATA giữ nguyên khi pha dữ liệu ghi bị chờ. | Lỗi |
| 20 | Chờ | `HREADY_TIMEOUT` | HREADY không LOW quá 1000 chu kỳ liên tiếp. | Liveness (VIP) |
| 21 | Chờ | `ADDR_STABLE` | HADDR của pha địa chỉ đang chờ giữ nguyên khi HREADY=0 (ngoại lệ IDLE→NONSEQ, INCR BUSY, ERROR). | Lỗi |
| 22 | Chờ | `CTRL_STABLE` | HTRANS/HSIZE/HBURST/HWRITE giữ nguyên khi HREADY=0 (các ngoại lệ của đặc tả). | Lỗi |
| 23 | Chờ | `CTRL_STABLE_HPROT` | HPROT giữ nguyên khi HREADY=0. | Lỗi |
| 24 | Chờ | `CTRL_STABLE_HMASTLOCK` | HMASTLOCK giữ nguyên khi HREADY=0 (cùng định thời với địa chỉ và điều khiển). | Lỗi |
| 25 | Chờ | `HREADY_MAX_WAIT` | Slave không nên chèn quá 16 wait state cho một transfer. | Khuyến nghị |
| 26 | Response | `IDLE_BUSY_ZERO_WAIT` | Transfer IDLE/BUSY nhận OKAY không wait state. | Lỗi |
| 27 | Response | `ERROR_CYCLE1` | Chu kỳ đầu của ERROR: HRESP=1 với HREADY=0. | Lỗi |
| 28 | Response | `ERROR_CYCLE2_READY` | Chu kỳ thứ hai của ERROR: HREADY=1. | Lỗi |
| 29 | Response | `ERROR_CYCLE2_RESP` | Chu kỳ thứ hai của ERROR: HRESP vẫn =1. | Lỗi |
| 30 | Response | `ERROR_CYCLE2_HTRANS` | Chu kỳ thứ hai của ERROR: master huỷ (IDLE) hoặc giữ nguyên pha địa chỉ đang chờ. | Lỗi |
| 31 | Reset | `RESET_VALUES_HTRANS` | HTRANS là IDLE khi HRESETn LOW. | Lỗi |
| 32 | Reset | `RESET_VALUES_HREADY` | HREADY (HREADYOUT của slave) ở HIGH khi HRESETn LOW. | Lỗi |
| 33 | Reset | `RESET_VALUES_CTRL` | Địa chỉ và điều khiển (HADDR, HWRITE, HSIZE, HBURST, HPROT, HMASTLOCK) ở mức hợp lệ khi HRESETn LOW. | Lỗi |
| 34 | Reset | `RESET_VALUES_HRESP` | HRESP nên là OKAY khi HRESETn LOW (IHI 0033A không quy định; VIP báo cảnh báo). | Khuyến nghị |
| 35 | X/Z | `NO_X_HWDATA` | HWDATA không X/Z trên byte lane hoạt động khi pha dữ liệu ghi hoàn tất. | Lỗi |
| 36 | X/Z | `NO_X_HRDATA` | HRDATA không X/Z trên byte lane hoạt động khi đọc hoàn tất với OKAY. | Lỗi |
| 37 | X/Z | `NO_X_HTRANS` | HTRANS không X/Z khi ra khỏi reset. | Lỗi |
| 38 | X/Z | `NO_X_HRESP` | HRESP không X/Z khi ra khỏi reset. | Lỗi |
| 39 | X/Z | `NO_X_ADDR` | HADDR không X/Z khi HTRANS khác IDLE. | Lỗi |
| 40 | X/Z | `NO_X_CTRL` | HWRITE/HSIZE/HBURST (và HREADY – SVA) không X/Z. | Lỗi |
| 41 | X/Z | `NO_X_HPROT` | HPROT không X/Z khi HTRANS khác IDLE. | Lỗi |
| 42 | X/Z | `NO_X_HMASTLOCK` | HMASTLOCK không X khi HTRANS khác IDLE (HMASTLOCK không nối, Z, được chấp nhận). | Lỗi |
| 43 | X/Z | `NO_X_HSEL` | HSEL không X/Z khi một transfer NONSEQ/SEQ được nhận. | Lỗi |
| 44 | Cấu hình | `AHB_BUS_WIDTH` | Bus dữ liệu rộng 8, 16, 32, 64, 128, 256, 512 hoặc 1024 bit. | Lỗi |

### 5.3 AXI Protocol Checker — 133 quy tắc (ARM IHI 0022E)
Mã nguồn: [`axi/sv/checks/axi_protocol_checker.sv`](../axi/sv/checks/axi_protocol_checker.sv). Tuỳ chọn trong `axi_agent_cfg`:
- `chk_x_attr`: X/Z trên AxID, AxLOCK, AxCACHE, AxPROT, AxQOS, AxREGION;
- `chk_eos`: kiểm tra lệnh dở dang khi kết thúc mô phỏng (`EOS_*_OUTSTANDING`);
- `strict_rec`;
- `id_width`: số bit ID dùng để ghép response với yêu cầu.

| # | Nhóm | Quy tắc | Nội dung | Mức |
|:---:|:---|:---|:---|:---:|
| 1 | Reset | `AXI_ERRM_AWVALID_RESET` | AWVALID ở LOW khi ARESETn LOW. | Lỗi |
| 2 | Reset | `AXI_ERRM_ARVALID_RESET` | ARVALID ở LOW khi ARESETn LOW. | Lỗi |
| 3 | Reset | `AXI_ERRM_WVALID_RESET` | WVALID ở LOW khi ARESETn LOW. | Lỗi |
| 4 | Reset | `AXI_ERRS_RVALID_RESET` | RVALID ở LOW khi ARESETn LOW. | Lỗi |
| 5 | Reset | `AXI_ERRS_BVALID_RESET` | BVALID ở LOW khi ARESETn LOW. | Lỗi |
| 6 | Reset | `RESET_EXIT_VALID` | Tại sườn đầu tiên sau reset mọi VALID còn LOW (chỉ lên từ sườn sau). | Lỗi |
| 7 | X/Z | `NO_X_awvalid` | AWVALID không X/Z. | Lỗi |
| 8 | X/Z | `NO_X_wvalid` | WVALID không X/Z. | Lỗi |
| 9 | X/Z | `NO_X_arvalid` | ARVALID không X/Z. | Lỗi |
| 10 | X/Z | `NO_X_SLAVE_VALID` | BVALID/RVALID không X/Z. | Lỗi |
| 11 | X/Z | `NO_X_READY` | AWREADY/WREADY/BREADY/ARREADY/RREADY không X/Z. | Lỗi |
| 12 | X/Z | `NO_X_AW_PAYLOAD` | AWADDR/AWLEN/AWSIZE/AWBURST không X/Z khi AWVALID=1. | Lỗi |
| 13 | X/Z | `NO_X_AW_ATTR` | AWID/AWLOCK/AWCACHE/AWPROT/AWQOS/AWREGION không X/Z khi AWVALID=1. | Lỗi |
| 14 | X/Z | `NO_X_AR_PAYLOAD` | ARADDR/ARLEN/ARSIZE/ARBURST không X/Z khi ARVALID=1. | Lỗi |
| 15 | X/Z | `NO_X_AR_ATTR` | ARID/ARLOCK/ARCACHE/ARPROT/ARQOS/ARREGION không X/Z khi ARVALID=1. | Lỗi |
| 16 | X/Z | `NO_X_WSTRB` | WSTRB không X/Z khi WVALID=1. | Lỗi |
| 17 | X/Z | `NO_X_WLAST` | WLAST không X/Z khi WVALID=1. | Lỗi |
| 18 | X/Z | `NO_X_WDATA` | WDATA không X/Z trên byte lane có WSTRB=1. | Lỗi |
| 19 | X/Z | `NO_X_BRESP` | BRESP không X/Z khi BVALID=1. | Lỗi |
| 20 | X/Z | `NO_X_BID` | BID không X/Z khi BVALID=1. | Lỗi |
| 21 | X/Z | `NO_X_RRESP` | RRESP không X/Z khi RVALID=1. | Lỗi |
| 22 | X/Z | `NO_X_RLAST` | RLAST không X/Z khi RVALID=1. | Lỗi |
| 23 | X/Z | `NO_X_RID` | RID không X/Z khi RVALID=1. | Lỗi |
| 24 | X/Z | `NO_X_RDATA` | RDATA không X/Z trên byte lane hoạt động (response OKAY/EXOKAY). | Lỗi |
| 25 | Phụ thuộc | `B_BEFORE_AW` | BVALID chỉ được bật sau handshake AW của transaction. | Lỗi |
| 26 | Phụ thuộc | `B_BEFORE_WLAST` | BVALID chỉ được bật sau beat W cuối (WLAST) của chính transaction đó (write cũ nhất của BID). | Lỗi |
| 27 | Region | `AXREGION_4KB_CONST` | AxREGION không đổi trong một vùng địa chỉ 4KB. | Lỗi |
| 28 | Phụ thuộc | `R_BEFORE_AR` | RVALID chỉ được bật khi có transaction đọc đã handshake AR. | Lỗi |
| 29 | Phụ thuộc | `B_SAME_CYCLE_AW` | BVALID không được bật ngay trong chu kỳ của handshake AW (A3.3.1). | Lỗi |
| 30 | Phụ thuộc | `B_SAME_CYCLE_WLAST` | BVALID không được bật ngay trong chu kỳ của handshake WLAST. | Lỗi |
| 31 | Phụ thuộc | `R_SAME_CYCLE_AR` | RVALID không được bật ngay trong chu kỳ của handshake AR. | Lỗi |
| 32 | AW | `AW_TIMEOUT` | AWREADY phải đến trong 1000 chu kỳ. | Liveness (VIP) |
| 33 | AW | `AW_STABLE` | AWVALID giữ HIGH tới khi AWREADY=1. | Lỗi |
| 34 | AW | `AW_STABLE_ADDR` | AWADDR giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 35 | AW | `AW_STABLE_LEN` | AWLEN giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 36 | AW | `AW_STABLE_SIZE` | AWSIZE giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 37 | AW | `AW_STABLE_BURST` | AWBURST giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 38 | AW | `AW_STABLE_ID` | AWID giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 39 | AW | `AW_STABLE_LOCK` | AWLOCK giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 40 | AW | `AW_STABLE_CACHE` | AWCACHE giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 41 | AW | `AW_STABLE_PROT` | AWPROT giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 42 | AW | `AW_STABLE_QOS` | AWQOS giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 43 | AW | `AW_STABLE_REGION` | AWREGION giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 44 | AW | `AW_STABLE_USER` | AWUSER giữ nguyên khi AWVALID=1, AWREADY=0. | Lỗi |
| 45 | AW | `AW_4KB` | Burst INCR không vượt ranh giới 4KB. | Lỗi |
| 46 | AW | `AW_WRAP_LEN` | Burst WRAP có 2, 4, 8 hoặc 16 beat. | Lỗi |
| 47 | AW | `AW_WRAP_ALIGN` | Địa chỉ burst WRAP căn theo AWSIZE. | Lỗi |
| 48 | AW | `AW_FIXED_LEN` | Burst FIXED tối đa 16 beat. | Lỗi |
| 49 | AW | `AW_SIZE_LIMIT` | AWSIZE không vượt độ rộng bus. | Lỗi |
| 50 | AW | `AW_NO_RSVD_BURST` | AWBURST khác 0b11 (reserved). | Lỗi |
| 51 | AW | `AW_CACHE_RSVD` | AWCACHE: Non-modifiable phải có [3:2]=00 (mã reserved). | Lỗi |
| 52 | AW | `AW_EXCL_LEN` | Exclusive access tối đa 16 beat. | Lỗi |
| 53 | AW | `AW_EXCL_SIZE` | Exclusive access có tổng byte là lũy thừa 2, tối đa 128. | Lỗi |
| 54 | AW | `AW_EXCL_ALIGN` | Địa chỉ exclusive access căn theo tổng số byte. | Lỗi |
| 55 | AW | `AW_EXCL_FIXED` | Exclusive access không nên dùng burst FIXED (VIP báo cảnh báo). | Khuyến nghị |
| 56 | AW | `AW_EXCL_CACHEABLE` | AWCACHE của exclusive access không là Cacheable (AWCACHE[3:2]=00). | Lỗi |
| 57 | AR | `AR_TIMEOUT` | ARREADY phải đến trong 1000 chu kỳ. | Liveness (VIP) |
| 58 | AR | `AR_STABLE` | ARVALID giữ HIGH tới khi ARREADY=1. | Lỗi |
| 59 | AR | `AR_STABLE_ADDR` | ARADDR giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 60 | AR | `AR_STABLE_LEN` | ARLEN giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 61 | AR | `AR_STABLE_SIZE` | ARSIZE giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 62 | AR | `AR_STABLE_BURST` | ARBURST giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 63 | AR | `AR_STABLE_ID` | ARID giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 64 | AR | `AR_STABLE_LOCK` | ARLOCK giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 65 | AR | `AR_STABLE_CACHE` | ARCACHE giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 66 | AR | `AR_STABLE_PROT` | ARPROT giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 67 | AR | `AR_STABLE_QOS` | ARQOS giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 68 | AR | `AR_STABLE_REGION` | ARREGION giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 69 | AR | `AR_STABLE_USER` | ARUSER giữ nguyên khi ARVALID=1, ARREADY=0. | Lỗi |
| 70 | AR | `AR_4KB` | Burst INCR không vượt ranh giới 4KB. | Lỗi |
| 71 | AR | `AR_WRAP_LEN` | Burst WRAP có 2, 4, 8 hoặc 16 beat. | Lỗi |
| 72 | AR | `AR_WRAP_ALIGN` | Địa chỉ burst WRAP căn theo ARSIZE. | Lỗi |
| 73 | AR | `AR_FIXED_LEN` | Burst FIXED tối đa 16 beat. | Lỗi |
| 74 | AR | `AR_SIZE_LIMIT` | ARSIZE không vượt độ rộng bus. | Lỗi |
| 75 | AR | `AR_NO_RSVD_BURST` | ARBURST khác 0b11 (reserved). | Lỗi |
| 76 | AR | `AR_CACHE_RSVD` | ARCACHE: Non-modifiable phải có [3:2]=00 (mã reserved). | Lỗi |
| 77 | AR | `AR_EXCL_LEN` | Exclusive access tối đa 16 beat. | Lỗi |
| 78 | AR | `AR_EXCL_SIZE` | Exclusive access có tổng byte là lũy thừa 2, tối đa 128. | Lỗi |
| 79 | AR | `AR_EXCL_ALIGN` | Địa chỉ exclusive access căn theo tổng số byte. | Lỗi |
| 80 | AR | `AR_EXCL_FIXED` | Exclusive access không nên dùng burst FIXED (VIP báo cảnh báo). | Khuyến nghị |
| 81 | AR | `AR_EXCL_CACHEABLE` | ARCACHE của exclusive access không là Cacheable (ARCACHE[3:2]=00). | Lỗi |
| 82 | Lite | `LITE_AW_LEN` | AXI4-Lite: AWLEN = 0. | Lỗi |
| 83 | Lite | `LITE_AW_SIZE` | AXI4-Lite: AWSIZE bằng độ rộng bus. | Lỗi |
| 84 | Lite | `LITE_AW_BURST` | AXI4-Lite: AWBURST = INCR. | Lỗi |
| 85 | Lite | `LITE_AW_LOCK` | AXI4-Lite: không có exclusive write (AWLOCK = 0). | Lỗi |
| 86 | Lite | `LITE_AR_LEN` | AXI4-Lite: ARLEN = 0. | Lỗi |
| 87 | Lite | `LITE_AR_SIZE` | AXI4-Lite: ARSIZE bằng độ rộng bus. | Lỗi |
| 88 | Lite | `LITE_AR_BURST` | AXI4-Lite: ARBURST = INCR. | Lỗi |
| 89 | Lite | `LITE_AR_LOCK` | AXI4-Lite: không có exclusive read (ARLOCK = 0). | Lỗi |
| 90 | Lite | `LITE_BRESP_EXOKAY` | AXI4-Lite: BRESP không là EXOKAY. | Lỗi |
| 91 | Lite | `LITE_RRESP_EXOKAY` | AXI4-Lite: RRESP không là EXOKAY. | Lỗi |
| 92 | Lite | `LITE_DATA_WIDTH` | AXI4-Lite: bus dữ liệu 32 hoặc 64 bit (kiểm tra cấu hình). | Lỗi |
| 93 | W | `W_TIMEOUT` | WREADY phải đến trong 1000 chu kỳ. | Liveness (VIP) |
| 94 | W | `W_STABLE` | WVALID giữ HIGH tới khi WREADY=1. | Lỗi |
| 95 | W | `W_STABLE_DATA` | WDATA giữ nguyên khi WVALID=1, WREADY=0. | Lỗi |
| 96 | W | `W_STABLE_STRB` | WSTRB giữ nguyên khi WVALID=1, WREADY=0. | Lỗi |
| 97 | W | `W_STABLE_LAST` | WLAST giữ nguyên khi WVALID=1, WREADY=0. | Lỗi |
| 98 | W | `W_STABLE_USER` | WUSER giữ nguyên khi WVALID=1, WREADY=0. | Lỗi |
| 99 | W | `WSTRB_ACTIVE_LANES` | WSTRB chỉ bật trên byte lane hoạt động của beat (narrow, unaligned, WRAP, FIXED), kể cả dữ liệu W đến trước AW. | Lỗi |
| 100 | W | `WLAST_POSITION` | WLAST chỉ được bật ở beat thứ AWLEN+1 (báo khi WLAST đến sớm). | Lỗi |
| 101 | W | `WLAST_NOT_EARLY` | Beat thứ AWLEN+1 phải có WLAST (báo khi burst đủ beat mà thiếu WLAST). | Lỗi |
| 102 | W | `WLAST_MATCH_AWLEN` | Burst W đến trước AW có số beat bằng AWLEN+1. | Lỗi |
| 103 | W | `WSTRB_IDLE` | Khi WVALID=0, WSTRB nên ở 0 hoặc giữ giá trị trước. | Khuyến nghị |
| 104 | Độc quyền | `EXCL_WR_BEFORE_RD_DONE` | Exclusive write không phát trước khi exclusive read cùng ID hoàn tất. | Lỗi |
| 105 | Độc quyền | `EXCL_WR_MATCH` | Exclusive write cùng ID có địa chỉ, size, length như exclusive read trước đó. | Lỗi |
| 106 | Độc quyền | `EXCL_WR_EXOKAY_NO_RD` | Không có EXOKAY cho exclusive write không có exclusive read tương ứng. | Lỗi |
| 107 | Độc quyền | `EXCL_WR_CTRL_MATCH` | Tín hiệu điều khiển (AxBURST, AxCACHE, AxPROT) của exclusive write giống exclusive read cùng ID. | Lỗi |
| 108 | Độc quyền | `EXCL_WR_AFTER_RD_OKAY` | Không nên phát exclusive write khi exclusive read cùng ID nhận OKAY (slave không hỗ trợ exclusive). | Khuyến nghị |
| 109 | Độc quyền | `EXCL_WR_EXOKAY_RD_OKAY` | Không có EXOKAY cho exclusive write khi exclusive read của nó nhận OKAY. | Lỗi |
| 110 | Độc quyền | `EXCL_EXOKAY_AFTER_CONFLICT` | Không có EXOKAY khi một ID khác đã ghi vào vùng được đặt chỗ sau exclusive read. | Lỗi |
| 111 | B | `B_TIMEOUT` | BREADY phải đến trong 1000 chu kỳ. | Liveness (VIP) |
| 112 | B | `B_STABLE` | BVALID giữ HIGH tới khi BREADY=1. | Lỗi |
| 113 | B | `B_STABLE_RESP` | BRESP giữ nguyên khi BVALID=1, BREADY=0. | Lỗi |
| 114 | B | `B_STABLE_ID` | BID giữ nguyên khi BVALID=1, BREADY=0. | Lỗi |
| 115 | B | `B_STABLE_USER` | BUSER giữ nguyên khi BVALID=1, BREADY=0. | Lỗi |
| 116 | B | `BRESP_EXOKAY_MATCH` | BRESP=EXOKAY chỉ cho exclusive write. | Lỗi |
| 117 | B | `BID_MATCH` | BID khớp một AWID đang chờ response (đúng thứ tự trong cùng ID). | Lỗi |
| 118 | R | `R_TIMEOUT` | RREADY phải đến trong 1000 chu kỳ. | Liveness (VIP) |
| 119 | R | `R_STABLE` | RVALID giữ HIGH tới khi RREADY=1. | Lỗi |
| 120 | R | `R_STABLE_DATA` | RDATA giữ nguyên khi RVALID=1, RREADY=0. | Lỗi |
| 121 | R | `R_STABLE_RESP` | RRESP giữ nguyên khi RVALID=1, RREADY=0. | Lỗi |
| 122 | R | `R_STABLE_LAST` | RLAST giữ nguyên khi RVALID=1, RREADY=0. | Lỗi |
| 123 | R | `R_STABLE_ID` | RID giữ nguyên khi RVALID=1, RREADY=0. | Lỗi |
| 124 | R | `R_STABLE_USER` | RUSER giữ nguyên khi RVALID=1, RREADY=0. | Lỗi |
| 125 | R | `RRESP_EXOKAY_MATCH` | RRESP=EXOKAY chỉ cho exclusive read. | Lỗi |
| 126 | R | `RLAST_POSITION` | RLAST chỉ được bật ở beat thứ ARLEN+1 (báo khi RLAST đến sớm). | Lỗi |
| 127 | R | `RLAST_NOT_EARLY` | Beat thứ ARLEN+1 phải có RLAST (báo khi burst đủ beat mà thiếu RLAST). | Lỗi |
| 128 | R | `RID_MATCH` | RID khớp một ARID đang chờ dữ liệu. | Lỗi |
| 129 | B | `B_RESP_TIMEOUT` | Lệnh ghi đã được nhận AW có response B trong `resp_timeout` chu kỳ. | Liveness (VIP) |
| 130 | R | `R_RESP_TIMEOUT` | Lệnh đọc đã được nhận AR có beat RLAST trong `resp_timeout` chu kỳ. | Liveness (VIP) |
| 131 | Kết thúc | `EOS_WDATA_OUTSTANDING` | Cuối mô phỏng không còn burst ghi thiếu dữ liệu W hoặc thiếu địa chỉ. | Lỗi |
| 132 | Kết thúc | `EOS_WRITE_OUTSTANDING` | Cuối mô phỏng không còn lệnh ghi đã đủ dữ liệu mà chưa có response B. | Lỗi |
| 133 | Kết thúc | `EOS_READ_OUTSTANDING` | Cuối mô phỏng không còn lệnh đọc chưa nhận đủ dữ liệu. | Lỗi |

---

## 6. Configuration Objects

Ba VIP dùng cùng bố cục: `<p>_agent_cfg` cho mỗi agent (master hoặc slave, kèm tuỳ chọn checker của bus đó) và `<p>_env_cfg` cho env. Env cfg được đặt vào `config_db` với khoá `"cfg"`; env tự đặt agent cfg cho từng agent và checker.

### 6.1 Trường chung

| Class | Fields chung | Helper |
|-------|--------------|--------|
| `<p>_agent_cfg` | `is_active`, `agent_id`, `vif`, `vif_name`, `addr_width`, `data_width`, `min_resp_delay`, `max_resp_delay`, `err_inject_pct` (slave chủ động), `strict_rec` | `resolve_vif(comp)`: `vif`, nếu null thì `config_db` theo `vif_name`, rồi `"vif"` |
| `<p>_env_cfg` | `num_masters`, `num_slaves`, `addr_width`, `data_width`, `has_scoreboard`, `has_coverage`, `has_checker`, `has_perf_monitor`, `expect_okay_resp`, `watchdog_timeout`, `master_cfg[]`, `slave_cfg[]` | `configure(m = -1, s = -1)`: tạo agent cfg (master ACTIVE, slave PASSIVE) |

### 6.2 Trường riêng theo giao thức

| Class | Fields riêng |
|-------|--------------|
| `apb_agent_cfg` | `apb_version` (env copy từ `apb_env_cfg`), `start_addr`, `end_addr` (slave trả lời và monitor báo trong dải này), `has_error_response` (SLVERR ngoài dải), các cờ `chk_*`, `pready_timeout` |
| `apb_env_cfg` | `apb_version` (APB3/APB4, đặt cả cờ SVA `sva_apb4`); `set_slave_addr_map()`, `get_slave_idx_by_addr()` |
| `ahb_agent_cfg` | `chk_reset_hready`, `chk_no_x_hresp`, `hready_timeout` (giới hạn `HREADY_TIMEOUT`, mặc định 1000 chu kỳ), `continue_after_error` (master: 0 = huỷ phần còn lại của burst sau ERROR, 1 = tiếp tục burst; IHI 0033A 5.1.3) |
| `axi_agent_cfg` | `protocol` (AXI4 / AXI4-Lite), `id_width`, `enable_exclusive`, `enable_ooo_response` (R và B), `enable_read_interleave`, `max_outstanding` (slave), `max_outstanding_wr/rd` (master), `bready/rready_backpressure_pct`, `ready_after_valid_pct` (master giữ `BREADY`/`RREADY` thấp tới khi thấy `BVALID`/`RVALID` với một tỷ lệ phản hồi, A3.2.1; slave mà `VALID` phụ thuộc `READY` sẽ treo), `wvalid_gap_pct` (master hạ `WVALID` 1–2 chu kỳ trước một tỷ lệ beat ghi, A3.2.1), `w_after_aw_pct` (với một tỷ lệ burst ghi, master bật `WVALID` 1–2 chu kỳ sau `AWVALID` của burst đó, không chờ `AWREADY`, A3.3.1), `wready_backpressure_pct` (slave giữ `WREADY` thấp một chu kỳ trước một tỷ lệ beat ghi), `err_inject_flags/after_n/addr`, `chk_x_attr`, `handshake_timeout` (giới hạn `*_TIMEOUT`, mặc định 1000 chu kỳ), `resp_timeout` (giới hạn `B_RESP_TIMEOUT` / `R_RESP_TIMEOUT`, mặc định 5000 chu kỳ, 0 = tắt); `set_error()`, `clear_errors()`, `mask_id()` |
| `axi_env_cfg` | `protocol`, `id_width`, `scb_pairing` (0: giao dịch hai phía không tương ứng một-một, ví dụ qua cầu nối hoặc bộ chuyển độ rộng; scoreboard chỉ dùng mô hình bộ nhớ của phía master, theo độ rộng bus của master) |

### 6.3 AMBA System

| Class | Fields | Helper |
|-------|--------|--------|
| `amba_sys_cfg` | `ports[]` (`amba_port_cfg`), `regions[]` (`amba_region`), `num_trans`, `num_unmapped`, `has_scoreboard`, `max_report` | `add_axi_port`, `add_ahb_port`, `add_apb_port`, `add_region`, `port(name)`, `route(master, addr)`, `reverse(port, addr)` |
| `amba_port_cfg` | `name`, `proto`, `role`, `is_active`, `vif_name`, `unmapped_err`, `max_beats`, `axi`/`ahb`/`apb` (env cfg của cổng) | `data_bytes()` |
| `amba_region` | `lo`, `hi`, `port`, `slave_base`, `masters[]`, `check_data`, `slave_err` | `allows`, `contains`, `to_slave` |

---

## 7. Sequence Library

Thư viện của mỗi VIP có ba tầng: sequence thao tác (một giao dịch / một burst), sequence kịch bản (ghép từ sequence thao tác bằng `uvm_do_with`) và sequence của slave. Mọi tham số là trường `rand` có ràng buộc `soft` làm giá trị mặc định, nên sequence được khởi chạy với ràng buộc inline:

```systemverilog
`uvm_do_with(wr, { addr == 'h100; data == 'hCAFE; })            // trong một sequence
`uvm_do_on_with(wr, vsqr.master_sqr[0], { addr == 'h100; })     // trong một virtual sequence
void'(wr.randomize() with { addr == 'h100; }); wr.start(sqr);   // trong một test
```

Constructor đặt cùng giá trị mặc định, nên sequence được gán trường trực tiếp (không randomize) cũng sinh giao dịch hợp lệ. `<p>_base_seq` lấy cấu hình agent từ sequencer (độ rộng bus, AXI4-Lite) để tạo item phù hợp.

### 7.1 AXI Sequences (`axi/sv/seq_lib/`)

| Sequence | Mô tả |
|----------|-------|
| `axi_master_write_seq`, `axi_master_read_seq` | Một giao dịch: `addr`, `id`, `len`, `size`, `burst`, `lock`, `cache`, `prot`, `qos`, `region`, `data[]`, `strb[]` (0: tự tính theo các byte lane hoạt động của beat), `delay`; mặc định một beat INCR 32 bit; luật hợp lệ (mã burst, độ dài WRAP/FIXED, 4KB) là ràng buộc cứng. Ghi: `resp`, `chk_resp`/`exp_resp`; đọc: `data[]`, `resp[]`, `chk_data`/`exp_data[]`, `chk_resp`/`exp_resp` |
| `axi_master_write_read_seq` | Ghi rồi đọc lại một burst và tự so sánh các byte đã ghi |
| `axi_master_sanity_seq` | Ghi/đọc đơn và burst 4 beat (tự so sánh) |
| `axi_master_ooo_seq` | Nhiều giao dịch chồng nhau với các ID khác nhau |
| `axi_wrap_seq`, `axi_unaligned_narrow_seq` | Burst WRAP; transfer narrow và không căn lề |
| `axi_exclusive_seq` | Cặp đọc/ghi độc quyền |
| `axi_lite_write_seq`, `axi_lite_read_seq`, `axi_lite_wr_rd_seq` | Dạng AXI4-Lite của hai sequence thao tác (một beat, word); `axi_lite_wr_rd_seq` ghi `num_regs` thanh ghi rồi đọc lại và so sánh |
| `axi_regression_vseq` | Virtual sequence: ghi/đọc tự so sánh, INCR8, WRAP4, narrow, burst ngẫu nhiên trong khối 4KB `base` |
| `axi_vseq_sanity`, `axi_vseq_exclusive` | Virtual sequence chạy qua `axi_virtual_sequencer` |
| `axi_slave_response_seq`, `axi_slave_error_seq` | Slave sequence: `resp[0]` và `resp_delay` của mỗi item quyết định phản hồi của slave chủ động; `axi_slave_error_seq` trả lỗi với tỉ lệ `error_rate`, trong đó `decerr_pct` phần trăm là DECERR |
| `axi_random_burst_seq` | Giao dịch ngẫu nhiên có ràng buộc (FIXED/INCR/WRAP, mọi kích thước tới độ rộng bus, strobe ngẫu nhiên) trong một cửa sổ địa chỉ `base`/`window`; phát liên tục không chờ phản hồi, tự chờ khi giao dịch mới chồng lấn giao dịch đang chờ; `max_len` (độ dài INCR lớn nhất), `random_attr` (ngẫu nhiên `AxQOS`/`AxREGION`/`AxPROT`/`AxCACHE` hợp lệ), `wrap_en`/`fixed_en` (cho phép burst WRAP/FIXED, tắt khi DUT không hỗ trợ) |

### 7.2 AHB Sequences (`ahb/sv/seq_lib/`)

| Sequence | Mô tả |
|----------|-------|
| `ahb_master_single_write_seq`, `ahb_master_single_read_seq` | Một transfer SINGLE: `addr`, `data`, `size`, `prot`, `lock`, `delay`. Mặc định trả về khi pha địa chỉ được chấp nhận (transfer liên tiếp vẫn pipeline); `wait_resp = 1`, `exp_mask != 0` hoặc `chk_resp = 1` làm sequence chờ pha dữ liệu (`rdata` lấy từ đúng byte lane, `resp`) |
| `ahb_master_write_read_seq` | Ghi rồi đọc lại và tự so sánh |
| `ahb_master_incr_burst_seq`, `ahb_master_wrap_seq` | Burst INCR, burst WRAP4/8/16 (dạng rút gọn của `ahb_burst_seq`) |
| `ahb_master_addr_sweep_seq` | Ghi cả dải word với mẫu theo địa chỉ rồi đọc lại (`check = 1`: tự so sánh) |
| `ahb_regression_vseq` | Virtual sequence: ghi/đọc tự so sánh ba kích thước, mọi loại burst, burst ngẫu nhiên, quét địa chỉ |
| `ahb_multi_size_seq` | Transfer 8/16/32 bit |
| `ahb_cross_1kb_seq` | Burst cố ý vượt ranh giới 1KB (dùng trong test phát hiện lỗi) |
| `ahb_slave_response_seq`, `ahb_slave_error_seq` | Slave sequence: OKAY với chu kỳ chờ trong `[min_delay, max_delay]`; ERROR với tỉ lệ `error_rate` (cùng tham số ở APB và AXI) |
| `ahb_random_burst_seq` | Burst ngẫu nhiên (mọi HBURST, kích thước, hướng) có chu kỳ BUSY (`busy_pct`, `max_busy`) và khoảng IDLE 0..`max_idle` trước mỗi burst; một hoặc nhiều cửa sổ địa chỉ `bases[$]` |
| `ahb_burst_seq` | Một burst mô tả ở mức burst: `start_addr`, `burst`, `size`, `direction`, `num_beats` (INCR), `lock` (`HMASTLOCK`), `max_busy`, `wdata[]`; sinh các beat NONSEQ/SEQ với địa chỉ INCR/WRAP, trả `rdata[]`/`resp[]` khi `collect_rdata = 1` |

### 7.3 APB Sequences (`apb/sv/seq_lib/`)

| Sequence | Mô tả |
|----------|-------|
| `apb_master_single_write_seq`, `apb_master_single_read_seq` | Một giao dịch: `addr`, `data`, `strb` (mặc định bật mọi bit), `prot`, `delay`; `chk_resp`/`exp_resp`; đọc: `exp_data`/`exp_mask` (tự so sánh), trả `rdata`, `resp` |
| `apb_master_burst_write_seq`, `apb_master_burst_read_seq` | Chuỗi transfer tới các word liên tiếp (`random_data`, `random_strb` tuỳ chọn) |
| `apb_master_back2back_seq` | Giao dịch không có chu kỳ IDLE xen giữa |
| `apb_master_write_read_seq` | Ghi rồi đọc lại và so các byte đã ghi |
| `apb_master_addr_sweep_seq`, `apb_master_random_seq` | Quét dải địa chỉ (`check = 1`: tự so sánh); `num_trans` giao dịch ngẫu nhiên trong `[addr_lo:addr_hi]`, tỉ lệ ghi `wr_pct` |
| `apb_master_error_seq` | Ghi vào địa chỉ không căn lề (`PADDR_ALIGNMENT`, chế độ strict) |
| `apb_slave_response_seq`, `apb_slave_error_seq` | Slave sequence: chu kỳ chờ, phản hồi lỗi |
| `apb_regression_vseq`, `apb_multi_master_wr_rd_vseq` | Virtual sequence (`seq_lib/apb_vseq_lib.sv`, gốc `apb_virtual_base_seq`) |
### 7.4 AMBA System Sequence

| Sequence | Mô tả |
|----------|-------|
| `amba_sys_base_vseq` | Gốc: `p_sequencer` là `amba_sys_vsqr`; `windows(m)` (lát cửa sổ của master m), thao tác `axi_write/axi_write_pattern/axi_read`, `ahb_write/ahb_read` (đơn hoặc burst), `apb_write/apb_read`, `write_block/read_block` (độc lập giao thức) — đều dựng từ sequence của ba VIP |
| `amba_sys_traffic_vseq` | Mọi master ACTIVE song song: ghi/đọc lại và đọc ngẫu nhiên trong các vùng `check_data`, rồi truy cập ngoài map (`unmapped_err`) |
| `amba_chain_vseq` (`amba/tests/amba_system_test.sv`) | Kịch bản có định hướng của chuỗi cầu nối: sanity, WRAP/FIXED, 12 mẫu WSTRB thưa, narrow, lan truyền lỗi từ APB |

---

## 8. Scoreboard

### 8.1 Per-Protocol Scoreboards

| Scoreboard | Đầu vào | Kiểm tra |
|:---|:---|:---|
| `axi_scoreboard` | `master_export` (monitor master), `slave_export` (monitor slave) | shadow memory theo byte (byte lane theo `data_width` thật, FIXED/INCR/WRAP, narrow, unaligned); đọc so trên các byte lane của beat; exclusive; response (`SCB_RESP`); ghép master/slave theo nội dung; byte của lần ghi bị reset cắt ngang thành chưa xác định |
| `ahb_scoreboard` | `master_export` (monitor master), `slave_export` (monitor slave) | ghi/đọc theo byte lane của `bus_bytes`; bỏ qua byte chưa ghi; `AHB_SCB_RESP` cho ERROR; ghép master/slave theo chiều, địa chỉ, `HSIZE`, so sánh cả `HPROT`, `HMASTLOCK` (`AHB_SCB_PAIR`) |
| `apb_scoreboard` | `master_export` (monitor master), `slave_export` (monitor slave) | ghi theo `PSTRB`, đọc so bằng `===` (bắt X); `APB_SCB_RESP` cho PSLVERR; ghép master/slave theo chiều, địa chỉ (`APB_SCB_PAIR`) |

Dữ liệu đọc trong seq item là kiểu 4 trạng thái (`logic`), nên X trên bus đến được scoreboard. Các hàm của scoreboard là `virtual`: có thể thay mô hình tham chiếu bằng một lớp con và factory override (mục 12.4).

Chính sách phản hồi lỗi: `axi_env_cfg.expect_okay_resp`, `ahb_env_cfg.expect_okay_resp`, `apb_env_cfg.expect_okay_resp` (mặc định 1 = lỗi bất ngờ là UVM_ERROR; đặt 0 khi test chủ động tạo lỗi và kiểm tra theo cách khác).

### 8.2 Scoreboard hệ thống theo address map (`amba_sys_scoreboard`)

Adapter của mỗi giao thức chuyển item của monitor thành danh sách byte (địa chỉ byte, giá trị 4 trạng thái, cờ lỗi): AXI theo `WSTRB` (ghi) hoặc các byte lane hoạt động của beat (đọc), AHB theo `HSIZE` và `HADDR`, APB theo `PSTRB` (ghi; APB3: mọi byte lane) hoặc mọi byte lane (đọc). Byte của master được định tuyến qua address map tới (cổng slave, địa chỉ slave); byte của slave phải thuộc một vùng của cổng đó. Byte được ghép theo (cổng slave, địa chỉ) theo cả hai thứ tự đến, nên hỗ trợ ghi posted và data phase bị kéo dài sau interconnect.

| Quy tắc | Ý nghĩa |
|:---|:---|
| `SYS_WDATA` | byte ghi của master tới slave với giá trị khác |
| `SYS_WR_LOST` | byte ghi (OKAY) không bao giờ tới slave (cuối test) |
| `SYS_WR_SPURIOUS` | slave nhận byte ghi không master nào phát (cuối test) |
| `SYS_RDATA` | dữ liệu đọc của master khác dữ liệu slave trả |
| `SYS_RD_UNSEEN` | master đọc (OKAY) một byte mà slave không trả (cuối test) |
| `SYS_SLV_RDATA` | slave trả dữ liệu khác giá trị ghi cuối cùng tại đó (vùng `check_data`) |
| `SYS_ERR_LOST` | slave trả lỗi nhưng master nhận OKAY |
| `SYS_SLV_RESP` | slave trả OKAY trong vùng `slave_err` |
| `SYS_DECODE` | truy cập ngoài map của master nhận OKAY (cổng `unmapped_err`) |
| `SYS_ROUTE` | slave nhận truy cập mà không vùng nào ánh xạ tới cổng đó |
| `SYS_NO_TRAFFIC` | không có byte nào được kiểm |

Phản hồi lỗi phía master tự nó không phải lỗi: byte của một transfer kết thúc bằng lỗi không bắt buộc phải tới slave. Báo cáo cuối test liệt kê số byte ghi/đọc/lỗi theo từng cổng và từng vùng.

### 8.2a Đo hiệu năng hệ thống (`amba_sys_perf`)

Mỗi cổng (`amba_port_cfg.perf`, mặc định bật, kể cả cổng MONITOR trên bus trung gian) có bộ đo hiệu năng của giao thức. Ba bộ đo dùng chung định nghĩa số đo `vip_perf_stats` (`common/vip_perf_stats.svh`):

| Số đo | AXI | AHB | APB |
|:---|:---|:---|:---|
| busy (độ bận) | chu kỳ có handshake W hoặc R | data phase hoàn tất (transfer có HSEL) | PSEL = 1 |
| stall (kẹt) | có VALID mà chưa READY trên một kênh | data phase bị HREADY giữ thấp | ACCESS với PREADY = 0 |
| latency | AW→B, AR→RLAST theo ID | địa chỉ được nhận → data phase xong | SETUP → ACCESS xong |
| byte | số bit WSTRB được bật / 2^ARSIZE mỗi beat | 2^HSIZE | PSTRB (ghi APB4) / độ rộng bus |

Kèm theo: chuỗi kẹt dài nhất, số giao dịch đang chờ tối đa, histogram latency (<2, <4, …, ≥128 chu kỳ), băng thông theo cửa sổ `perf_window` chu kỳ (đỉnh, thấp nhất, timeline). Cuối test `amba_sys_perf` in bảng toàn hệ (MB/s ghi/đọc, util%, stall%, latency TB/max, outstanding, MB/s đỉnh), đánh dấu `HOT` (util ≥ `perf_hot_util`, mặc định 70%) và `STALL` (stall ≥ `perf_hot_stall`, mặc định 30%), nêu bus bận nhất, kẹt nhất, latency cao nhất, và băng thông theo từng vùng của address map. Với `perf_csv = 1` hoặc `+AMBA_PERF_CSV`, ghi `amba_perf_<test>.csv` (một dòng mỗi cổng) và `amba_perf_timeline_<test>.csv` (MB/s của mọi cổng theo từng cửa sổ) để vẽ đồ thị. Ví dụ: `amba_soc_perf_test`.

Kiểm định bộ đo: với `+VIP_PERF_RAW`, mỗi bộ đo in một dòng `PERF_RAW` chứa các bộ đếm thô; `scripts/perf_validation.py` chạy các kịch bản có dump VCD và so các bộ đếm đó với `scripts/perf_reference.py`, một hiện thực độc lập tính lại số đo từ wave mô phỏng. Ba test `apb_vip_perf_check_test`, `ahb_perf_check_test`, `axi_vip_perf_check_test` so các bộ đếm với giá trị giải tích khi slave chèn 0, 1 và 3 chu kỳ chờ. `amba_soc_sweep_test` thay một yếu tố của hệ SoC qua `+SOC_STREAMS=<n>`, `+SOC_MEM_DELAY=<d>`, `+SOC_APB_WAIT=<w>`, hoặc qua tham số của testbench (`XBAR_S_THREADS`, `XBAR_M_ISSUE`, `BRIDGE_SYNC_DEPTH`) truyền cho `vopt -G`; `amba_xil_soc_sweep_test` chọn đích của `cpu0` bằng `+XIL_CPU_TARGET=mem|ahb`. `scripts/perf_stats.py` chạy các thí nghiệm đó với nhiều seed và tính trung bình, độ lệch chuẩn, cùng số transaction đang xử lý trung bình (`wr_L`, `rd_L`, theo định luật Little) từ các bộ đếm thô.

### 8.3 Register layer (RAL)

Mỗi VIP có một adapter `uvm_reg_adapter`: `apb_reg_adapter`, `ahb_reg_adapter` (`provides_responses = 1`), `axi_reg_adapter` (trường `protocol` chọn AXI4 hoặc AXI4-Lite). Đặt `data_bytes` theo độ rộng bus để dữ liệu nằm đúng byte lane.
Các test RAL dùng dự đoán tường minh: một `uvm_reg_predictor` nối với monitor của master cập nhật mirror theo giao dịch quan sát được trên bus.
```systemverilog
// build_phase
adapter   = ahb_reg_adapter::type_id::create("adapter");
predictor = uvm_reg_predictor#(ahb_seq_item)::type_id::create("predictor", this);
// connect_phase
adapter.data_bytes = env_cfg.data_width / 8;
model.default_map.set_sequencer(env.master_agt[0].sequencer, adapter);
model.default_map.set_auto_predict(0);
predictor.map     = model.default_map;
predictor.adapter = adapter;
env.master_agt[0].ap.connect(predictor.bus_in);
```
`common/vip_test_reg_block.svh` có khối thanh ghi mẫu (8 thanh ghi 32 bit) và `vip_ral_suite_seq` (hw_reset, bit_bash, ghi/đọc so với giá trị đã ghi). Ví dụ: `apb_vip_ral_test`, `ahb_ral_test`, `axi_vip_ral_test`.

### 8.4 Độ bao phủ chức năng

`<p>_coverage` lấy mẫu từ monitor. Các covergroup được tạo theo cấu hình bus (độ rộng dữ liệu, APB3/APB4, `id_width`, AXI4/AXI4-Lite) mà env truyền qua `config_db` trước khi tạo bộ thu, và các tổ hợp mà đặc tả cấm nằm trong `ignore_bins`, nên tỉ lệ báo cáo là tỉ lệ đóng độ bao phủ. Mỗi test in `[COV] <covergroup> xx%` ở `report_phase`; regression gộp UCDB của các test 32 bit theo từng VIP vào `regression/results/func_cov_<vip>.txt` (tổng hợp) và `func_cov_<vip>_bins.txt` (từng bin). Kết quả hiện tại: 100% ở cả ba VIP.

### 8.5 Expected-error (test phát hiện lỗi)

`common/vip_expect_catcher.svh` (một bản dùng chung, ba package include qua `+incdir` của `<p>/sv`), tự cài bởi env:
```systemverilog
// trong build_phase của test, trước super.build_phase()
uvm_config_db#(string)::set(null, "*", "vip_expect", "SCB_FAIL,SCB_RESP,B_STABLE");
```
hoặc plusarg `+VIP_EXPECT=SCB_FAIL,B_STABLE`. Token khớp với ID của báo cáo hoặc `[RULE]` trong nội dung. Lỗi khớp → `UVM_INFO VIP_EXPECTED` + `BUG DETECTED: <token> (xN)`; token không xuất hiện → `UVM_ERROR VIP_EXPECT_MISS`; lỗi khác vẫn là UVM_ERROR.

Khi một thiết kế có lỗi đã biết mà phần lớn test không nhắm tới, test có thể miễn quy tắc đó bằng `vip_waive` (hoặc `+VIP_WAIVE=`): lỗi khớp được hạ thành `UVM_WARNING VIP_WAIVED` (tối đa 5 thông điệp mỗi quy tắc), không bắt buộc phải xuất hiện, và cuối test được liệt kê là `WAIVED: <token> (xN)`. Lỗi đó vẫn phải được giữ trong một test riêng khai báo `vip_expect`, ví dụ `axil_ram_same_cycle_test` của `rtl_demo/sim/axil_ram_forencich`:

```systemverilog
uvm_config_db#(string)::set(null, "*", "vip_waive", "B_SAME_CYCLE_AW,B_SAME_CYCLE_WLAST,R_SAME_CYCLE_AR");
```

---

## 9. Active vs Passive Mode

| Mode | Mô tả | Khi nào dùng |
|------|--------|-------------|
| `UVM_ACTIVE` | Agent có Driver + Sequencer + Monitor. | VIP đóng vai master/slave (không có RTL ở phía đó). |
| `UVM_PASSIVE` | Agent chỉ có Monitor. | RTL đã điều khiển bus (DUT, bridge). |

- APB: `env_cfg.slave_cfg[i].is_active`, hoặc `apb_base_test::vip_slave_active = 1`, hoặc `+VIP_SLAVE_ACTIVE`.
- AHB: `env_cfg.slave_cfg[i].is_active`.
- AXI: `axi_base_test::use_rtl_dut = 0`, hoặc `+VIP_SLAVE_ACTIVE` (dùng với top `work.tb_vip`).
- System test: AXI master ACTIVE; AHB master, APB master/slave PASSIVE.

---

## 10. Danh sách Tests và Benchmark có sẵn

### 10.1 Test VIP độc lập
| VIP | Test |
|:---|:---|
| APB (16) | `apb_vip_perf_check_test`, `apb_sanity_test`, `apb_burst_test`, `apb_random_test`†, `apb_back2back_test`, `apb_addr_sweep_test`, `apb_regression_test`, `apb_active_slave_test`, `apb_vip_sanity_test`, `apb_vip_master_error_test`*, `apb_vip_slave_error_test`*, `apb_buggy_slave_test`*, `apb_vip_cb_err_inj_test`*, `apb_vip_ral_test`, `apb_vip_slave_cb_err_inj_test`*, `apb_vip_reset_test`† (`+VIP_RESET_AT=<ns>`) |
| AHB (20 + 1 biến thể VIP) | `ahb_perf_check_test`, `ahb_regression_test`, `ahb_addr_sweep_test` (test dựng sẵn, cùng `ahb_smoke_test`, `ahb_rand_test`), `ahb_sanity_test`, `ahb_single_rw_test`*, `ahb_buggy_slave_test`*, `ahb_wrap_1kb_test`*, `ahb_active_slave_test`, `ahb_active_slave_wait_test`, `ahb_err_inj_test`*, `ahb_rtl_error_test`*, `ahb_random_burst_test`† (và biến thể `+VIP_SLAVE_ACTIVE`), `ahb_cb_err_inj_test`*, `ahb_ral_test`, `ahb_slave_seq_test`*, `ahb_locked_test`, `ahb_slave_cb_err_inj_test`*, `ahb_reset_test`† (`+VIP_RESET_AT`); top `tb_ahb_multi`: `ahb_multi_slave_test`†, `ahb_multi_ral_test` |
| AXI (23 + 6 biến thể VIP) | `axi_regression_test` (test dựng sẵn, cùng `axi_smoke_test`, `axi_rand_test`; chạy trên `tb_top` và `tb_vip`), `axi_sanity_test`, `axi_ooo_test`, `axi_rtl_test`, `axi_mixed_burst_test`, `axi_err_inj_test`*, `axi_exclusive_test`, `axi_lite_test`, `axi_unaligned_narrow_test`, `axi_buggy_ram_test`* (`+AXI_DUT=BUGGY`), `axi_random_test`†, `axi_random_top_test`†; top `tb_vip`: `axi_vip_ooo_test`, `axi_vip_exclusive_test`, `axi_vip_err_resp_test`*, `axi_vip_outstanding_test`†, `axi_vip_ral_test`, `axi_vip_ral_corrupt_test`*, `axi_vip_slave_seq_test`*, `axi_vip_slave_cb_err_inj_test`*, `axi_vip_perf_check_test`, `axi_vip_lite_test`* (môi trường AXI4-Lite), `axi_vip_reset_test`† (`+VIP_RESET_AT`) |
| Bus 128 bit | `ahb_multi_slave_test`†, `ahb_multi_ral_test` (thư viện `ahb/sim/work_w128`); `axi_random_test`†, `axi_random_top_test`†, `axi_vip_ral_test`, `axi_vip_ral_corrupt_test`* (thư viện `axi/sim/work_w128`) |
| AMBA (28 lần chạy) | top `amba_tb_top` (AXI → cầu nối Kasugano → AHB → cầu nối Roa Logic → bộ nhớ APB): `amba_system_test`, `amba_fault_test`* (`+AMBA_FAULT=PSTRB|PWDATA`), `amba_bridge_burst_test`*, `amba_bridge_resp_test`*, `amba_bridge_wstrb_test`* (lỗi của cầu nối AXI→AHB); top `amba_soc_tb` (2 master AXI + 1 master AHB, crossbar Forencich, interconnect AHB Lattice, cầu nối Kasugano và Roa, apb_mux Roa Logic, 4 slave): `amba_soc_test`†, `amba_soc_wait_test`† (wait state ở mọi slave VIP, back-pressure ở master AXI), `amba_soc_perf_test` (báo cáo hiệu năng, CSV), `amba_soc_bridge_test`*, `amba_soc_fault_test`* (`+SOC_FAULT=AWADDR|HRDATA`), `amba_soc_sweep_test` (thí nghiệm thay đổi một yếu tố, ngoài regression); top `amba_xil_soc_tb` (IP Xilinx Vivado ở dạng RTL: register slice, crossbar 1×2, data FIFO, cầu nối AXI→AHB, AHB→AXI, MMU, AXI→APB; 2 master, 3 slave, 5 bus trung gian): `amba_xil_soc_test`†, `amba_xil_soc_wait_test`†, `amba_xil_soc_perf_test` |
| Selftest checker (3) | `apb_checker_selftest`*, `ahb_checker_selftest`*, `axi_checker_selftest`* (top riêng `tb_*_chk_selftest`) |

(*) test phát hiện lỗi / tiêm lỗi, có khai báo expected-error. (†) test ngẫu nhiên, regression chạy với mọi seed của `-Seeds`.

DUT mặc định của testbench độc lập là bản golden (`apb_slave_mem`, `ahb_slave_mem`, `axi_ram`); bản lỗi chọn bằng `+APB_DUT=BUGGY`, `+AHB_DUT=BUGGY`, `+AXI_DUT=BUGGY` (một số test phát hiện lỗi tự chọn).

### 10.2 Bộ Kiểm Chuẩn 24 Thiết Kế RTL Mã Nguồn Mở (`rtl_demo/`) — 131 test
- **APB (8)**: `apb_gpio_roalogic`, `apb_timer_efabless`, `apb_pwm_coppola`, `apb_mux_roalogic`, `apb_uart_roalogic`, `apb_spi_qubit`, `E_apb_slave_dutt`, `E_apb_uart_patra`.
- **AHB (5)**: `ahb_sram_roalogic`, `ahb_timer_roalogic`, `ahb_gpio_efabless`, `ahb_memory_roalogic`, `E_ahb_slave_yadav`.
- **AXI (6)**: `axi_ram_forencich`, `axil_ram_forencich`, `axi_register_forencich`, `axi_fifo_forencich`, `axi_to_axil_forencich`, `E_axi_ram_buggy`.
- **Bridge & crossbar (5)**: `ahb_to_apb_shalan`, `ahb_to_apb_roalogic`, `axi_to_apb_zipcpu`, `axi_to_ahb_kasugano`, `axi_crossbar_forencich`.

Ngoài ra: `lattice_ip/` (5 IP, 32 test; các test dựng sẵn của AHB/APB VIP được đăng ký bằng `VIP_TEST_ON` trên base test của từng IP, hai interconnect có hai master của VIP) và `vivado_ip/` (8 IP Xilinx mô phỏng ở dạng RTL, 53 test; các test dựng sẵn của AXI/AHB VIP đăng ký trên `vivado_axi_base_test` và base test của các cầu nối; RTL dùng chung trong `vivado_ip/xilinx_rtl`, biên dịch bằng `compile_xilinx_rtl.do`; testbench chung của các IP AXI một đường `vivado_ip/common/tb_axi_path.sv`). `apb_gpio_roalogic` có thêm `apb_gpio_ral_test` (mô hình thanh ghi qua `create_regmodel()`).

---

## 11. Chạy mô phỏng (QuestaSim)

### 11.1 Toàn bộ regression
```bat
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1 -Only apb,ahb,axi,amba
powershell -ExecutionPolicy Bypass -File scripts\run_full_regression.ps1 -Only ahb_w128,axi_w128 -Seeds 12345,7,8,9
```
Test ngẫu nhiên chạy với mọi seed của `-Seeds` (mặc định 12345, 1, 2, 3); log của seed khác 12345 có hậu tố `_s<seed>`. Kết quả: `regression/results/summary.txt`, `results.csv` (seed, PASS/FAIL, `BugsDetected`), log từng test, `rtl_master.ucdb`, `rtl_cov_totals.txt`, `rtl_cov_bydu.txt`, và độ bao phủ chức năng `func_cov_<vip>.txt`. Tiêu chí PASS: `UVM_ERROR = 0` và `UVM_FATAL = 0`. Trên Linux, `scripts/run_regression.sh [suite ...]` chạy các suite VIP (apb, ahb, ahb_w128, axi, axi_w128, amba) với cùng danh sách test và tiêu chí.

### 11.2 Từng phân hệ
```bat
cd apb\sim  & run_questa.bat apb_sanity_test
cd apb\sim  & run_all_tests.bat
cd ahb\sim  & run.bat ahb_rtl_error_test
cd ahb\sim  & run_all_tests.bat
cd axi\sim  & run_questa.bat axi_buggy_ram_test work.tb_top +AXI_DUT=BUGGY
cd axi\sim  & run_questa.bat axi_vip_ooo_test work.tb_vip
cd axi\sim  & run_all_tests.bat
cd amba\sim & run_questa.bat amba_system_test
cd amba\sim & run_questa.bat amba_soc_test amba_soc_tb
```

### 11.3 Benchmark
```bat
cd rtl_demo\sim & call run_all_demos.bat
cd rtl_demo\sim\axi_ram_forencich & run_axi_ram.bat
```
Mỗi suite ghi log vào `logs\`, UCDB vào `ucdb\`, và in coverage RTL (VIP không bật coverage). Suite nào có `cov_exclude.do` (danh sách `coverage exclude` kèm lý do cho mã không thể đạt tới: phụ thuộc tham số, tín hiệu buộc cố định, hành vi của slave đi kèm, mã hoá trạng thái không tồn tại) thì xuất thêm `cov_excluded.txt` là độ bao phủ sau loại trừ. Các suite trong `lattice_ip/` và `vivado_ip/` làm tương tự; RTL của IP Xilinx được biên dịch với coverage trong `compile_xilinx_rtl.do` (trừ mô hình hành vi `fifo_generator`, `blk_mem_gen`), UCDB gộp là `ucdb\merged.ucdb`.

### 11.4 Tuỳ chọn biên dịch và chạy
- `+VIP_RESET_AT=<ns>` (lúc chạy, mọi testbench dùng `<p>_tb_harness`): kéo reset xuống 5 chu kỳ tại thời điểm đó, dùng cho các test reset. Mọi driver và monitor tự khởi động lại sau reset; item bị cắt ngang được trả về sequence với `aborted = 1`.
- `+define+VIP_NO_SVA`: bỏ SVA trong interface.
- `+<P>_ADDR_LO=<hex>`, `+<P>_ADDR_HI=<hex>`, `+<P>_NUM_TRANS=<n>` (lúc chạy, `<P>` = `APB`, `AHB`, `AXI`): cửa sổ địa chỉ và số giao dịch của các test dựng sẵn.
- `+DUMP` (lúc chạy, `ahb/tb/tb_top.sv`, `axi/tb/tb_top.sv`, testbench Lattice AHB): ghi waveform VCD.
- `+VIP_STRICT` (lúc chạy): quy tắc khuyến nghị báo `UVM_ERROR` thay vì `UVM_WARNING`.
- `+VIP_NO_CHECKER`, `+VIP_NO_SCOREBOARD`, `+VIP_NO_COVERAGE`, `+VIP_NO_PERF` (lúc chạy, base test của ba VIP): bỏ từng phần của môi trường, dùng khi đo chi phí mô phỏng; `+VIP_NO_CHECKER` tắt cả checker thủ tục và SVA của interface.
- `+VIP_PERF_RAW` (lúc chạy): bộ đo hiệu năng in các bộ đếm thô (`PERF_RAW`).
- `+define+AHB_IF_DATA_WIDTH=<n>` (AHB, 32–256), `+define+AXI_IF_DATA_WIDTH=<n> +define+AXI_MAX_DATA_WIDTH=<n>` (AXI): độ rộng bus dữ liệu. Biên dịch mỗi độ rộng vào một thư viện riêng, ví dụ:
  ```bat
  cd ahb\sim
  vlib work_w128
  vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../sv ../sv/ahb_if.sv ../sv/ahb_pkg.sv
  vlog -sv -timescale 1ns/1ps -work work_w128 +define+AHB_IF_DATA_WIDTH=128 +incdir+../tb +incdir+../tests +incdir+../sv ../tb/tb_ahb_multi.sv
  vsim -c work_w128.tb_ahb_multi +UVM_TESTNAME=ahb_multi_slave_test -do "run -all; quit -f"
  ```
- Cờ SVA của `apb_if`: `sva_apb4` (env tự đặt theo `apb_version`), `sva_penable_needs_psel` (tắt trên bus phía slave của interconnect có PENABLE dùng chung), `sva_pstrb_read_zero` (env đặt theo `chk_pstrb_read_zero` của agent).

### 11.5 Các thí nghiệm đánh giá
```bat
python scripts\fault_injection.py [--jobs 2] [--only F01,F07]          :: chèn lỗi vào RTL của rtl_demo, ghi thành phần phát hiện
python scripts\perf_validation.py [--seeds 12345,1,2]                    :: đối chiếu bộ đo hiệu năng với phép đo trên VCD
python scripts\perf_stats.py [--exp base_open,threads,...]               :: hiệu năng hệ SoC qua nhiều seed và các thí nghiệm
python scripts\sim_cost.py [--reps 5]                                    :: chi phí mô phỏng của từng phần môi trường
```
Các script cần các suite đã được biên dịch (chạy regression một lần trước). Kết quả nằm trong `regression/fault_injection`, `regression/perfval`, `regression/perfstats`, `regression/simcost`.

---

## 12. Mở rộng (Extension Guide)

### 12.1 Thêm Sequence mới

```systemverilog
class my_custom_seq extends axi_master_base_seq;
  `uvm_object_utils(my_custom_seq)
  rand bit [31:0] base;
  constraint c_def { soft base == 32'h1000; base[11:0] == 0; }
  function new(string name = "my_custom_seq"); super.new(name); base = 32'h1000; endfunction

  task body();
    axi_master_write_seq wr;
    axi_master_read_seq  rd;
    for (int i = 0; i < 4; i++) begin
      `uvm_do_with(wr, { addr == base + i * 64; len == 15; })
      `uvm_do_with(rd, { addr == base + i * 64; len == 15; })
    end
  endtask
endclass
```

Sequence mới nên ghép từ các sequence thao tác của VIP (không tự tạo seq item), và khai báo tham số là trường `rand` có giá trị mặc định `soft`, đặt cùng giá trị trong constructor.

### 12.2 Thêm Rule vào Protocol Checker

1. Trong `*_protocol_checker.sv`, gọi `check_rule("TEN_RULE", dieu_kien, "thông điệp")` cho quy tắc bắt buộc, hoặc `check_rec(...)` cho quy tắc khuyến nghị. Đặt lời gọi tại chỗ đã có đủ ngữ cảnh: với AXI là hàm của kênh tương ứng (`monitor_aw`, `monitor_w`, …) trong vòng lặp một tiến trình; với AHB là `track_burst` / `check_data_phase`.
2. Nếu cần, thêm assertion cùng tên vào interface (`sva_fail` hoặc `sva_rec`).
3. Thêm một kịch bản vi phạm và tên quy tắc vào `*_checker_selftest.sv`. Selftest phải tiếp tục PASS.

### 12.3 Tiêm vi phạm qua callback (master và slave)

Master driver của cả ba VIP gọi callback `pre_send(driver, item)` (một `task`) trước khi phát mỗi item (`apb_master_driver_cb`, `ahb_master_driver_cb`, `axi_master_driver_cb`). Trường `inject` của item (kiểu `<p>_inject_e`) yêu cầu driver cố ý vi phạm giao thức:
- APB: `APB_INJ_NO_SETUP`, `APB_INJ_ADDR_CHANGE_IN_WAIT`, `APB_INJ_ABORT`, `APB_INJ_STRB_ON_READ`;
- AHB: `AHB_INJ_UNALIGNED`, `AHB_INJ_ADDR_CHANGE_IN_WAIT`, `AHB_INJ_SIZE_CHANGE_IN_BURST`;
- AXI: `AXI_INJ_WLAST_EARLY`, `AXI_INJ_WLAST_DROP`.
```systemverilog
class my_cb extends ahb_master_driver_cb;
  `uvm_object_utils(my_cb)
  int n;
  function new(string name = "my_cb"); super.new(name); endfunction
  virtual task pre_send(ahb_master_driver driver, ahb_seq_item item);
    if (++n == 5) item.inject = AHB_INJ_UNALIGNED;
  endtask
endclass
// trong connect_phase / end_of_elaboration_phase của test:
uvm_callbacks#(ahb_master_driver, ahb_master_driver_cb)::add(env.master_agt[0].driver, cb);
```
Ví dụ đầy đủ: `apb_vip_cb_err_inj_test`, `ahb_cb_err_inj_test`, `axi_err_inj_test`.

Slave chủ động của cả ba VIP gọi callback `pre_respond(driver, rsp)` (`apb_slave_driver_cb`, `ahb_slave_driver_cb`, `axi_slave_driver_cb`) sau khi đã chọn câu trả lời (từ cấu hình hoặc slave sequence). `rsp` chứa yêu cầu và câu trả lời; callback có thể đổi `resp`/`resp_delay`, hoặc đặt `rsp.inject` thành một vi phạm phía slave:
- APB: `APB_INJ_SLV_PSLVERR_IN_WAIT` (`PSLVERR` trong chu kỳ chờ), `APB_INJ_SLV_RDATA_X` (`PRDATA = X`);
- AHB: `AHB_INJ_SLV_ERROR_ONE_CYCLE` (ERROR một chu kỳ), `AHB_INJ_SLV_RDATA_X`;
- AXI: `AXI_INJ_SLV_EXOKAY_NORMAL` (EXOKAY cho truy cập thường), `AXI_INJ_SLV_RDATA_X`.

Ví dụ: `apb_vip_slave_cb_err_inj_test`, `ahb_slave_cb_err_inj_test`, `axi_vip_slave_cb_err_inj_test`.

### 12.3a Truyền khoá và khoảng IDLE trên AHB

Master AHB đặt `HMASTLOCK` theo trường `lock` của item (lấy từ beat NONSEQ cho cả burst) và tự chèn một transfer IDLE sau chuỗi khoá trước transfer không khoá kế tiếp. Trường `delay` của beat NONSEQ là số transfer IDLE phát trước nó. Ví dụ: `ahb_locked_test` (dùng `ahb_burst_seq`).

### 12.4 Override Component qua Factory

```systemverilog
// Trong test:
axi_master_driver::type_id::set_type_override(my_custom_driver::get_type());
```

### 12.5 Tắt scoreboard/coverage/checker riêng lẻ

```systemverilog
env_cfg.has_scoreboard = 0;
env_cfg.has_coverage   = 0;
env_cfg.has_checker    = 0;   // cả protocol checker và SVA của interface (bit sva_en)
```

Lưu ý:
- Scoreboard của cả ba VIP báo `SCB_NO_TRAFFIC` nếu tới cuối test không nhận được giao dịch nào (thường do nối sai interface). Với DUT là ngoại vi có thanh ghi trạng thái, nên tắt scoreboard và so sánh giá trị đọc ngay trong test.
- `axi_env` tạo một protocol checker cho mỗi bus master và cho mỗi bus slave không trùng với bus master nào (ví dụ các cổng phía slave của interconnect).
- Độ rộng dữ liệu: APB 32 bit (`APB_MAX_DATA_WIDTH`); AHB tới 256 bit (`AHB_IF_DATA_WIDTH`, giới hạn `AHB_MAX_DATA_WIDTH_CFG`); AXI theo `AXI_IF_DATA_WIDTH`, giới hạn `AXI_MAX_DATA_WIDTH` (mặc định 64). Độ rộng chọn lúc biên dịch (mục 11.4).
- AHB nhiều slave: mỗi slave có interface riêng; testbench đặt `hready_from_slave = 0` trên các interface và tự tạo `HSEL`, `HREADY` (mux `HREADYOUT` theo pha dữ liệu). Ví dụ: `ahb/tb/tb_ahb_multi.sv`.
- Slave sau cổng master của interconnect AHB nhiều lớp (ví dụ Lattice `ahb_inter`): `HREADY` của bus slave là `HREADY` do interconnect cấp (`ahbl_mXX_hready_mstr_o`), `HREADYOUT` của slave đi ngược về interconnect; đặt `hready_from_slave = 0` và nối `HSEL`. Quy tắc `IDLE_BUSY_ZERO_WAIT` dùng `HREADYOUT` của slave (`slave_ready`) và chỉ áp dụng khi slave được chọn. Ví dụ: `amba/tb/amba_soc_tb.sv`.

---

## 13. FAQ

**Q: Protocol Checker báo lỗi — lỗi ở VIP hay DUT?**  
A: Protocol Checker giám sát **tín hiệu trên bus interface**. Nếu lỗi xảy ra ở tín hiệu do DUT drive (ví dụ: HREADY, PREADY, BRESP), thì lỗi thuộc về DUT. Checker chỉ là "cảnh sát giao thông" — nó phát hiện vi phạm, không tạo ra vi phạm.

**Q: Tôi muốn dùng nhiều AXI master, mỗi cái kết nối interface riêng?**  
A: Gán `vif` riêng cho mỗi `master_cfg[i].vif`. Mỗi agent sẽ drive/monitor trên interface của nó.

**Q: Có cần dùng amba_sys_env nếu DUT chỉ có 1 protocol?**  
A: Không. Dùng thẳng `axi_env`, `ahb_env`, hoặc `apb_env` (qua `<p>_base_test`) là đủ. `amba_sys_env` dùng khi hệ có nhiều master/slave, nhiều giao thức và cần kiểm dữ liệu end-to-end theo address map.

**Q: Slave RTL là khối thanh ghi (giá trị đọc khác giá trị ghi)?**  
A: Khai báo vùng của nó với `.check_data(0)`: scoreboard vẫn kiểm định tuyến, giá trị ghi tới slave, dữ liệu đọc master = dữ liệu slave trả và lan truyền lỗi, chỉ bỏ so sánh với bộ nhớ tham chiếu; traffic ngẫu nhiên không ghi vào vùng đó.
