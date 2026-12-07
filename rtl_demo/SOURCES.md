# Nguồn gốc 24 thiết kế RTL trong `rtl_demo/`

Thư mục `rtl_demo/` chứa 24 thiết kế dùng để đánh giá VIP: 23 thiết kế của bên thứ ba và một lõi cài lỗi do luận văn viết (`E_axi_ram_buggy`). Testbench và test của từng thiết kế nằm trong `rtl_demo/sim/<thư mục>/`; danh sách test là dòng `set TESTS=` trong script `run_*.bat` tương ứng.

Cột "Giấy phép" ghi theo header của chính các tệp trong repo. "Không có" nghĩa là tệp tải về không kèm thông tin giấy phép hay tác giả; nguồn ghi ở cột "Kho gốc" là nơi các tệp được lấy về và cần được kiểm tra lại trước khi phân phối tiếp.

| STT | Thư mục | Tệp RTL chính | Tác giả / nguồn | Kho gốc | Giấy phép (theo header) |
|:---:|:---|:---|:---|:---|:---|
| 1 | `apb_gpio_roalogic` | `apb_gpio.sv` | Roa Logic BV | https://github.com/roalogic/apb4_gpio | RoaLogic Non-Commercial License v1.0 |
| 2 | `ahb_sram_roalogic` | `ahb3lite_sram1rw.sv` | Roa Logic BV | https://github.com/roalogic/ahb3lite_memory | Giấy phép dạng BSD của Roa Logic |
| 3 | `axi_ram_forencich` | `axi_ram.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 4 | `ahb_to_apb_shalan` | `AHB_APB_BRIDGE.v` | Mohamed Shalan | https://github.com/shalan/SoCBUS | Apache 2.0 |
| 5 | `axi_to_apb_zipcpu` | `axil2apb.v`, `skidbuffer.v` | Gisselquist Technology (ZipCPU) | https://github.com/ZipCPU/wb2axip | Apache 2.0 |
| 6 | `axi_crossbar_forencich` | `axi_crossbar.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 7 | `axi_to_ahb_kasugano` | `axi2ahb_bridge_top.v` | KasuganoSoraaa | https://github.com/KasuganoSoraaa/simple-AXI2AHB-bridge | Không có |
| 8 | `E_apb_slave_dutt` | `apb_slave.v` | Dutt Panchal | GitHub: DuttPanchal04/APB-Master-Slave-Verilog-Simulation-Project | Không ghi rõ ("Open-Source / Academic") |
| 9 | `E_ahb_slave_yadav` | `AHB_Lite_Slave.v` | Sahithi Yadav | GitHub: nsahithiyadav06/AHB_LITE_Slave | MIT |
| 10 | `E_axi_ram_buggy` | `axi_ram_buggy.sv` | luận văn | — | — |
| 11 | `E_apb_uart_patra` | `APB_Slave.v` | Divyajyoti Patra | GitHub: Divyajyotipatra10/APB_UART_SLAVE | Không ghi rõ ("Open-Source / Academic") |
| 12 | `axil_ram_forencich` | `axil_ram.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 13 | `axi_register_forencich` | `axi_register.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 14 | `axi_fifo_forencich` | `axi_fifo.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 15 | `axi_to_axil_forencich` | `axi_axil_adapter.v` | Alex Forencich | https://github.com/alexforencich/verilog-axi | MIT |
| 16 | `ahb_to_apb_roalogic` | `ahb3lite_apb_bridge.sv` | Roa Logic BV | https://github.com/roalogic/ahb3lite_apb_bridge | RoaLogic Non-Commercial License v1.0 |
| 17 | `ahb_timer_roalogic` | `ahb3lite_timer.sv` | Roa Logic BV | https://github.com/roalogic/ahb3lite_timer | Giấy phép dạng BSD của Roa Logic |
| 18 | `ahb_gpio_efabless` | `EF_GPIO8_AHBL.v` | Efabless Corp. (M. Shalan) | https://github.com/efabless/EF_GPIO8 | Apache 2.0 |
| 19 | `ahb_memory_roalogic` | `ahb3lite_sram1rw.sv` | Roa Logic BV | https://github.com/roalogic/ahb3lite_memory | Giấy phép dạng BSD của Roa Logic |
| 20 | `apb_timer_efabless` | `EF_TCC32_apb.v` | Efabless Corp. (M. Shalan) | https://github.com/efabless/EF_TCC32 | Apache 2.0 |
| 21 | `apb_pwm_coppola` | `APB_PWM.sv`, `PWM.sv` | Ilario Coppola | https://github.com/flasonil/APB_PWM | Không có |
| 22 | `apb_mux_roalogic` | `apb_mux.sv` | Roa Logic BV | https://github.com/roalogic/apb4_mux | RoaLogic Non-Commercial License v1.0 |
| 23 | `apb_uart_roalogic` | `apb_uart16550.sv` | Roa Logic BV | https://github.com/roalogic/apb4_uart16550 | Giấy phép dạng BSD của Roa Logic |
| 24 | `apb_spi_qubit` | `spi_core.v` | qubitroics | https://github.com/qubitroics/apb_spi (đã bị gỡ khỏi GitHub, kiểm tra ngày 30/10/2026) | Không có |

Ghi chú:
- `ahb_memory_roalogic` và `ahb_sram_roalogic` dùng cùng tệp `ahb3lite_sram1rw.sv`; hai suite khác nhau ở kịch bản kiểm tra.
- Bốn thư mục `E_*` là các lõi có lỗi đã biết, dùng để kiểm tra khả năng phát hiện lỗi của VIP.
- RoaLogic Non-Commercial License chỉ cho phép dùng phi thương mại.
