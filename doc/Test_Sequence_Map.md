# Bản đồ test, testbench và sequence của dự án

Tài liệu tra cứu cho toàn bộ dự án: ba VIP, hệ thống AMBA, bộ benchmark `rtl_demo`, IP của Lattice và Xilinx. Với mỗi test: chạy trên testbench top nào, khởi chạy sequence nào và kiểm tra điều gì. Mỗi tên test, sequence, helper và testbench được ghi kèm file định nghĩa, có link tới đúng dòng (test dựng sẵn trỏ tới class mixin `<test>_m`). Chi tiết tham số của từng sequence nằm trong phần chú thích ngay trên mỗi class trong `seq_lib/`.

Mục lục: [Khung chung](#khung-chung) · [APB](#apb) · [AHB](#ahb) · [AXI](#axi) · [Testbench top của ba VIP](#testbench-top-của-ba-vip) · [Hệ thống AMBA](#hệ-thống-amba-amba) · [rtl_demo](#bộ-benchmark-rtl_demo-24-thiết-kế) · [Lattice](#ip-của-lattice-radiant-lattice_ip) · [Xilinx](#ip-của-xilinx-vivado-vivado_ip)

Các phần từ "Testbench top của ba VIP" trở đi liệt kê đủ mọi top, test và sequence theo source hiện tại; mô tả lấy từ chú thích trong code.

## Khung chung

| Lớp | File | Vai trò |
|:---|:---|:---|
| Base test | `<p>/tests/<p>_base_test.sv` | Dựng env từ cấu hình; helper `write_reg` / `read_reg` / `check_reg` / `send_read` (gọi sequence single write/read); knob `addr_lo`, `num_trans`, `mem_windows`, … |
| Test dựng sẵn (mixin) | `<p>/tests/<p>_generic_tests.sv` | Chạy được trên mọi testbench có slave dạng bộ nhớ; đăng ký trên base test của một DUT bằng `VIP_TEST_ON(NAME, MIXIN, BASE)` |
| Test tính năng / VIP | các file còn lại trong `tests/` | Kiểm tra một tính năng của VIP, hoặc VIP master ↔ VIP slave (không RTL) |
| Sequence tầng 1 — thao tác | `seq_lib/` | Một giao dịch: single write/read, write_read (tự so sánh), một burst |
| Sequence tầng 2 — kịch bản | `seq_lib/` | Random, back2back, sweep, wrap, ooo, exclusive… dựng từ tầng 1 |
| Sequence tầng 3 — slave | `seq_lib/` | Slave chủ động chọn phản hồi (OKAY có trễ, lỗi) |
| Virtual sequence | `<p>_vseq_lib.sv` | `<p>_regression_vseq`: chạy lần lượt các sequence của thư viện |

(*) test có khai báo lỗi mong đợi (`vip_expect`): test chạy kịch bản của nó như mọi test khác, và chỉ đạt khi VIP báo đúng các lỗi đã khai báo, không hơn không kém. Đó là lỗi của thiết kế được kiểm chứng, hoặc vi phạm do chính VIP cố ý tiêm vào để kiểm tra checker.

Cột **VIP: master / slave**: các agent VIP mà test khởi tạo: số master (active / passive) và số slave active của VIP. **active**: agent điều khiển bus (master phát giao dịch, slave trả lời như bộ nhớ); **passive**: agent chỉ giám sát. Slave của DUT RTL và các agent chỉ gắn lên bus RTL thuộc phần testbench top nên không ghi. **N**: số agent do testbench top mà test chạy trên đó quyết định (test dựng sẵn của VIP).

---

## APB

### Sequence

| Sequence | Ý nghĩa |
|:---|:---|
| `apb_master_single_write_seq` ([apb/sv/seq_lib/apb_master_single_write_seq.sv](../apb/sv/seq_lib/apb_master_single_write_seq.sv#L6)) / `apb_master_single_read_seq` ([apb/sv/seq_lib/apb_master_single_read_seq.sv](../apb/sv/seq_lib/apb_master_single_read_seq.sv#L6)) | Thực hiện một lần ghi APB tới địa chỉ và dữ liệu cho trước. Bản đọc tương ứng là `apb_master_single_read_seq` ([apb/sv/seq_lib/apb_master_single_read_seq.sv](../apb/sv/seq_lib/apb_master_single_read_seq.sv#L6)). |
| `apb_master_write_read_seq` ([apb/sv/seq_lib/apb_master_write_read_seq.sv](../apb/sv/seq_lib/apb_master_write_read_seq.sv#L6)) | Ghi một word rồi đọc lại đúng địa chỉ đó, so sánh ngay trong sequence trên các byte đã ghi, không phụ thuộc scoreboard. |
| `apb_master_burst_write_seq` ([apb/sv/seq_lib/apb_master_burst_write_seq.sv](../apb/sv/seq_lib/apb_master_burst_write_seq.sv#L6)) / `apb_master_burst_read_seq` ([apb/sv/seq_lib/apb_master_burst_read_seq.sv](../apb/sv/seq_lib/apb_master_burst_read_seq.sv#L6)) | Ghi `burst_len` word liên tiếp nhau. APB không có burst thật, nên đây là các transfer độc lập; bản đọc là `apb_master_burst_read_seq` ([apb/sv/seq_lib/apb_master_burst_read_seq.sv](../apb/sv/seq_lib/apb_master_burst_read_seq.sv#L6)). |
| `apb_master_back2back_seq` ([apb/sv/seq_lib/apb_master_back2back_seq.sv](../apb/sv/seq_lib/apb_master_back2back_seq.sv#L6)) | Phát các transfer tới những word liền nhau mà không có chu kỳ nghỉ, tức là pha SETUP của transfer sau bắt đầu ngay khi pha ACCESS của transfer trước kết thúc. |
| `apb_master_random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L6)) | Sinh transfer ngẫu nhiên trong cửa sổ `[addr_lo:addr_hi]`, ngẫu nhiên cả hướng, dữ liệu, PSTRB, PPROT và số chu kỳ nghỉ. Hai tham số `part` / `parts` cho phép nhiều master chia nhau cửa sổ theo từng khối 64 byte. |
| `apb_master_addr_sweep_seq` ([apb/sv/seq_lib/apb_master_addr_sweep_seq.sv](../apb/sv/seq_lib/apb_master_addr_sweep_seq.sv#L6)) | Quét bộ nhớ: ghi lần lượt từng word trong một dải địa chỉ với mẫu dữ liệu suy ra từ địa chỉ, sau đó đọc lại toàn bộ dải. |
| `apb_master_error_seq` ([apb/sv/seq_lib/apb_master_error_seq.sv](../apb/sv/seq_lib/apb_master_error_seq.sv#L6)) | Cố ý ghi vào các địa chỉ không căn theo word để kiểm tra rằng checker giao thức nhận ra. |
| `apb_slave_response_seq` ([apb/sv/seq_lib/apb_slave_response_seq.sv](../apb/sv/seq_lib/apb_slave_response_seq.sv#L6)) / `apb_slave_error_seq` ([apb/sv/seq_lib/apb_slave_error_seq.sv](../apb/sv/seq_lib/apb_slave_error_seq.sv#L6)) | Chạy trên slave chủ động của VIP, quyết định phản hồi cho từng transfer: OKAY sau một số chu kỳ chờ. Bản `apb_slave_error_seq` ([apb/sv/seq_lib/apb_slave_error_seq.sv](../apb/sv/seq_lib/apb_slave_error_seq.sv#L6)) trả PSLVERR. |
| `apb_regression_vseq` ([apb/sv/seq_lib/apb_vseq_lib.sv](../apb/sv/seq_lib/apb_vseq_lib.sv#L56)) | Virtual sequence chạy lần lượt các sequence thao tác và kịch bản của thư viện APB trên master 0, mỗi sequence với ràng buộc riêng. |
| `apb_multi_master_wr_rd_vseq` ([apb/sv/seq_lib/apb_vseq_lib.sv](../apb/sv/seq_lib/apb_vseq_lib.sv#L27)) | Mỗi master ghi rồi đọc lại một số word trong cửa sổ 4 KB riêng của nó, các master chạy song song. |

Base test: `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)): base test của APB VIP: env, helper, knob; `apb_vip_base_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L7)): VIP-to-VIP: slave agent chủ động; `apb_generic_test_m` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L21)): lớp nền của các test dựng sẵn (mixin); `apb_generic_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L59)): lớp nền generic trên `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)).

### Test

| Test | VIP: master / slave | Sequence / helper | Ý nghĩa |
|:---|:---|:---|:---|
| `apb_sanity_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L80)) | N active master | `apb_master_write_read_seq` ([apb/sv/seq_lib/apb_master_write_read_seq.sv](../apb/sv/seq_lib/apb_master_write_read_seq.sv#L6)) | Ghi một word rồi đọc lại và tự so sánh, để xác nhận nhanh rằng đường ghi và đường đọc tới slave đều hoạt động. |
| `apb_burst_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L105)) | N active master | `burst_write_seq` ([apb/sv/seq_lib/apb_master_burst_write_seq.sv](../apb/sv/seq_lib/apb_master_burst_write_seq.sv#L16)) + `burst_read_seq` ([apb/sv/seq_lib/apb_master_burst_read_seq.sv](../apb/sv/seq_lib/apb_master_burst_read_seq.sv#L13)) | Ghi một chuỗi word liên tiếp, sau đó đọc lại cả chuỗi. |
| `apb_random_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L123)) | N active master | `random_transfers` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L34)) → `apb_master_random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L6)) | Chạy giao dịch ngẫu nhiên đồng thời trên mọi master chủ động; mỗi master dùng các khối 64 byte riêng nên dữ liệu không đè lên nhau. |
| `apb_back2back_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L144)) | N active master | `apb_master_back2back_seq` ([apb/sv/seq_lib/apb_master_back2back_seq.sv](../apb/sv/seq_lib/apb_master_back2back_seq.sv#L6)) | Phát các transfer nối tiếp nhau không có chu kỳ nghỉ để kiểm tra slave theo kịp nhịp SETUP ngay sau ACCESS. |
| `apb_addr_sweep_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L166)) | N active master | `apb_master_addr_sweep_seq` ([apb/sv/seq_lib/apb_master_addr_sweep_seq.sv](../apb/sv/seq_lib/apb_master_addr_sweep_seq.sv#L6)) | Quét 256 byte đầu của cửa sổ địa chỉ: ghi từng word rồi đọc lại và tự so sánh. |
| `apb_regression_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L185)) | N active master | `apb_regression_vseq` ([apb/sv/seq_lib/apb_vseq_lib.sv](../apb/sv/seq_lib/apb_vseq_lib.sv#L56)) | Chạy `apb_regression_vseq` ([apb/sv/seq_lib/apb_vseq_lib.sv](../apb/sv/seq_lib/apb_vseq_lib.sv#L56)), tức là lần lượt toàn bộ sequence trong thư viện APB, kể cả các mẫu dữ liệu toàn bit 1 và toàn bit 0. |
| `apb_stress_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L213)) | N active master | `random_transfers` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L34)) + `back2back_seq` ([apb/sv/seq_lib/apb_master_back2back_seq.sv](../apb/sv/seq_lib/apb_master_back2back_seq.sv#L11)) | Giao dịch ngẫu nhiên trên mọi master cộng một chuỗi back-to-back ở master 0, trong khi mọi slave chủ động của VIP chèn chu kỳ chờ (`vip_slave_max_delay`). |
| `apb_error_resp_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L243)) | N active master | `random_transfers` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L34)) | Giao dịch ngẫu nhiên trong khi slave chủ động của VIP trả PSLVERR cho khoảng 20% số transfer; scoreboard coi các phản hồi lỗi này là được mong đợi. |
| `apb_active_slave_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L278)) | N active master / N active slave | `write_read_seq` ([apb/sv/seq_lib/apb_master_write_read_seq.sv](../apb/sv/seq_lib/apb_master_write_read_seq.sv#L14)) + burst | Bật slave của VIP ở chế độ chủ động làm bộ nhớ, rồi chạy ghi/đọc tự so sánh và các chuỗi burst giữa master VIP và slave VIP. |
| `apb_vip_sanity_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L21)) | 1 active master / 1 active slave | `random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L15)) + `apb_slave_response_seq` ([apb/sv/seq_lib/apb_slave_response_seq.sv](../apb/sv/seq_lib/apb_slave_response_seq.sv#L6)) | Master VIP chạy giao dịch ngẫu nhiên tới slave VIP; phản hồi của slave do `apb_slave_response_seq` ([apb/sv/seq_lib/apb_slave_response_seq.sv](../apb/sv/seq_lib/apb_slave_response_seq.sv#L6)) quyết định. |
| `apb_vip_master_error_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L52)) (*) | 1 active master / 1 active slave | `apb_master_error_seq` ([apb/sv/seq_lib/apb_master_error_seq.sv](../apb/sv/seq_lib/apb_master_error_seq.sv#L6)) | Master VIP cố ý phát các lần ghi vào địa chỉ không căn; test kiểm tra checker báo đúng vi phạm đã khai báo. |
| `apb_vip_slave_error_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L92)) (*) | 1 active master / 1 active slave | `random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L15)) + `apb_slave_error_seq` ([apb/sv/seq_lib/apb_slave_error_seq.sv](../apb/sv/seq_lib/apb_slave_error_seq.sv#L6)) | Slave VIP trả PSLVERR và chèn chu kỳ chờ theo `apb_slave_error_seq` ([apb/sv/seq_lib/apb_slave_error_seq.sv](../apb/sv/seq_lib/apb_slave_error_seq.sv#L6)); scoreboard phải báo đúng các phản hồi lỗi. |
| `apb_vip_cb_err_inj_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L29)) (*) | 1 active master / 1 active slave | helper + callback driver master | Dùng callback của driver master để tiêm vi phạm giao thức, ví dụ một pha ACCESS không có SETUP đứng trước, và kiểm tra checker phát hiện. |
| `apb_vip_slave_cb_err_inj_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L174)) (*) | 1 active master / 1 active slave | helper + callback driver slave | Dùng callback của driver slave để tiêm vi phạm ở phía slave và kiểm tra checker phát hiện. |
| `apb_vip_ral_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L69)) | 1 active master / 1 active slave | `vip_ral_suite_seq` ([common/vip_test_reg_block.svh](../common/vip_test_reg_block.svh#L78)) | Kiểm tra lớp thanh ghi (RAL) qua APB với bộ nhớ của slave VIP làm đích: giá trị reset, bit bash, rồi ghi/đọc ngẫu nhiên và so với mirror. |
| `apb_vip_reset_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L105)) | 1 active master / 1 active slave | `random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L15)) + helper | Reset bus giữa lúc đang có lưu lượng (`+VIP_RESET_AT`): các giao dịch dở dang được huỷ đúng cách, và sau reset các lần ghi/đọc mới vẫn được scoreboard kiểm tra đúng. |
| `apb_vip_perf_check_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L141)) | 1 active master / 1 active slave | helper `write_reg` / `read_reg` | Kiểm định bộ đo hiệu năng: slave của VIP chèn đúng 0, 1 rồi 3 chu kỳ chờ; ở mỗi mức, 8 lần ghi với strobe khác nhau và 8 lần đọc, rồi so phần tăng của số giao dịch, byte, latency, chu kỳ kẹt và chu kỳ bận với giá trị tính bằng công thức. |
| `apb_buggy_slave_test` ([apb/tests/apb_buggy_slave_test.sv](../apb/tests/apb_buggy_slave_test.sv#L6)) (*) | 1 active master | `random_seq` ([apb/sv/seq_lib/apb_master_random_seq.sv](../apb/sv/seq_lib/apb_master_random_seq.sv#L15)), `write_read_seq` ([apb/sv/seq_lib/apb_master_write_read_seq.sv](../apb/sv/seq_lib/apb_master_write_read_seq.sv#L14)) | Ghi rồi đọc lại tự so sánh và chạy giao dịch ngẫu nhiên trên `apb_slave_buggy` ([apb/tb/apb_slave_buggy.sv](../apb/tb/apb_slave_buggy.sv#L4)), một slave APB có cài lỗi có chủ đích. Test đạt khi VIP báo đúng các lỗi đã khai báo của slave này. |

---

## AHB

### Sequence

| Sequence | Ý nghĩa |
|:---|:---|
| `ahb_master_single_write_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L13)) / `ahb_master_single_read_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L79)) | Thực hiện một transfer SINGLE. Bản đọc `ahb_master_single_read_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L79)) có thêm `wait_resp`, `exp_mask`, `chk_resp` để chờ pha dữ liệu và tự kiểm tra kết quả. |
| `ahb_master_write_read_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L144)) | Ghi rồi đọc lại cùng địa chỉ và tự so sánh, không phụ thuộc scoreboard. |
| `ahb_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L255)) | Mô tả một burst ở mức burst: sequence tự sinh các beat NONSEQ/SEQ với địa chỉ INCR hoặc WRAP, các chu kỳ BUSY và HMASTLOCK; khi bật `collect_rdata` nó trả về dữ liệu đọc của từng beat. |
| `ahb_master_incr_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L178)) | Một burst INCR không định độ dài gồm `length` word. |
| `ahb_master_wrap_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L200)) | Một burst WRAP4, WRAP8 hoặc WRAP16 các word. |
| `ahb_cross_1kb_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L224)) | Sequence âm: một burst INCR4 cố ý vượt biên 1 KB tại 0x400, checker phải báo vi phạm. |
| `ahb_multi_size_seq` ([ahb/sv/seq_lib/ahb_multi_size_seq.sv](../ahb/sv/seq_lib/ahb_multi_size_seq.sv#L8)) | Trộn các transfer byte, halfword và word, có những transfer liền nhau khác kích thước, và kết thúc bằng một burst INCR4. |
| `ahb_master_addr_sweep_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L359)) | Quét bộ nhớ: ghi từng word trong dải địa chỉ theo mẫu suy từ địa chỉ, rồi đọc lại toàn bộ. |
| `ahb_random_burst_seq` ([ahb/sv/seq_lib/ahb_random_burst_seq.sv](../ahb/sv/seq_lib/ahb_random_burst_seq.sv#L11)) | Sinh burst ngẫu nhiên đủ các loại SINGLE, INCR, INCR4/8/16, WRAP4/8/16 với mọi kích thước transfer và chu kỳ BUSY; các knob `bases`, `min_bytes`, `max_bytes` giới hạn cửa sổ và kích thước theo những gì thiết kế chấp nhận. |
| `ahb_slave_response_seq` ([ahb/sv/seq_lib/ahb_slave_seq_lib.sv](../ahb/sv/seq_lib/ahb_slave_seq_lib.sv#L10)) / `ahb_slave_error_seq` ([ahb/sv/seq_lib/ahb_slave_seq_lib.sv](../ahb/sv/seq_lib/ahb_slave_seq_lib.sv#L36)) | Chạy trên slave chủ động của VIP: trả OKAY sau một số chu kỳ chờ. Bản `ahb_slave_error_seq` ([ahb/sv/seq_lib/ahb_slave_seq_lib.sv](../ahb/sv/seq_lib/ahb_slave_seq_lib.sv#L36)) trả ERROR hai chu kỳ theo một tỷ lệ. |
| `ahb_regression_vseq` ([ahb/sv/seq_lib/ahb_vseq_lib.sv](../ahb/sv/seq_lib/ahb_vseq_lib.sv#L23)) | Virtual sequence chạy lần lượt các sequence của thư viện AHB trong dải `[base, base+0x3FF]`. |

Base test: `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)): base test của AHB VIP: env, helper, knob; `ahb_generic_test_m` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L21)): lớp nền của các test dựng sẵn (mixin); `ahb_generic_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L66)): lớp nền generic trên `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)).

### Test

| Test | VIP: master / slave | Sequence / helper | Ý nghĩa |
|:---|:---|:---|:---|
| `ahb_smoke_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L87)) | N active master | `ahb_master_write_read_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L144)) | Ghi một word rồi đọc lại và tự so sánh tại `addr_lo`. |
| `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) | N active master | `random_bursts` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L34)) → `ahb_random_burst_seq` ([ahb/sv/seq_lib/ahb_random_burst_seq.sv](../ahb/sv/seq_lib/ahb_random_burst_seq.sv#L11)) | Chạy burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY, đồng thời trên mọi master chủ động; mỗi master dùng một phần riêng của cửa sổ bộ nhớ. |
| `ahb_addr_sweep_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L128)) | N active master | `ahb_master_addr_sweep_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L359)) | Quét 256 byte đầu của cửa sổ: ghi từng word rồi đọc lại và tự so sánh. |
| `ahb_regression_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L202)) | N active master | `ahb_regression_vseq` ([ahb/sv/seq_lib/ahb_vseq_lib.sv](../ahb/sv/seq_lib/ahb_vseq_lib.sv#L23)) | Chạy `ahb_regression_vseq` ([ahb/sv/seq_lib/ahb_vseq_lib.sv](../ahb/sv/seq_lib/ahb_vseq_lib.sv#L23)): ghi/đọc tự so sánh ở ba kích thước, mẫu toàn 1 và toàn 0, mọi loại HBURST, burst ngẫu nhiên và quét địa chỉ. |
| `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) | N active master | `random_bursts` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L34)) | Chạy 400 burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY trước một phần các beat SEQ và IDLE giữa các burst, trong khi mọi slave chủ động của VIP chèn 0–3 chu kỳ chờ. |
| `ahb_error_resp_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L182)) | N active master | `random_bursts` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L34)) | Chạy burst ngẫu nhiên trong khi slave chủ động của VIP trả ERROR hai chu kỳ cho khoảng 20% số transfer; scoreboard coi đây là lỗi được mong đợi. |
| `ahb_sanity_test` ([ahb/tests/ahb_sanity_test.sv](../ahb/tests/ahb_sanity_test.sv#L6)) | 1 active master | helper `write_reg`, `send_read` | Ghi rồi đọc lại hai word ở vùng địa chỉ hợp lệ của `ahb_slave_mem` ([ahb/rtl/ahb_slave_mem.sv](../ahb/rtl/ahb_slave_mem.sv#L4)); scoreboard kiểm tra dữ liệu. |
| `ahb_single_rw_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L172)) (*) | 1 active master | helper `write_reg`, `send_read` | Ghi rồi đọc lại một word tại 0x0, sau đó tại 0x10, trên `ahb_slave_buggy` ([ahb/rtl/ahb_slave_buggy.sv](../ahb/rtl/ahb_slave_buggy.sv#L1)) (tb_top tự chọn slave này). Ở 0x10, slave trả về dữ liệu đọc khác dữ liệu đã ghi và scoreboard báo `SCB_DATA_MISMATCH`. |
| `ahb_buggy_slave_test` ([ahb/tests/ahb_buggy_slave_test.sv](../ahb/tests/ahb_buggy_slave_test.sv#L4)) (*) | 1 active master | helper + `incr_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L186)) | Trên `ahb_slave_buggy` ([ahb/rtl/ahb_slave_buggy.sv](../ahb/rtl/ahb_slave_buggy.sv#L1)): ghi/đọc bình thường tại 0x0, ghi/đọc tại 0x10 và 0x20, rồi một burst INCR. Scoreboard thấy dữ liệu đọc sai tại 0x10, còn checker thấy phản hồi ERROR tại 0x20 chỉ kéo dài một chu kỳ thay vì hai. |
| `ahb_wrap_1kb_test` ([ahb/tests/ahb_wrap_1kb_test.sv](../ahb/tests/ahb_wrap_1kb_test.sv#L4)) (*) | 1 active master | `wrap_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L210)) + `ahb_cross_1kb_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L224)) | Chạy các burst WRAP, sau đó cố ý phát một burst vượt biên 1 KB để kiểm tra checker báo `BURST_1KB_BOUNDARY`. |
| `ahb_active_slave_test` ([ahb/tests/ahb_active_slave_test.sv](../ahb/tests/ahb_active_slave_test.sv#L6)) | 1 active master / 1 active slave | `multi_size_seq` ([ahb/sv/seq_lib/ahb_multi_size_seq.sv](../ahb/sv/seq_lib/ahb_multi_size_seq.sv#L10)) + `wrap_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L210)) | Master VIP làm việc với slave VIP chủ động (không có RTL): trộn kích thước transfer, một burst WRAP4 rồi đọc lại các word của nó. |
| `ahb_active_slave_wait_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L7)) | 1 active master / 1 active slave | `incr_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L186)) + `multi_size_seq` ([ahb/sv/seq_lib/ahb_multi_size_seq.sv](../ahb/sv/seq_lib/ahb_multi_size_seq.sv#L10)) | Slave VIP chèn chu kỳ chờ ngẫu nhiên, buộc master phải giữ nguyên pha địa chỉ của transfer kế tiếp trong lúc pha dữ liệu của transfer hiện tại bị kéo dài. |
| `ahb_err_inj_test` ([ahb/tests/ahb_err_inj_test.sv](../ahb/tests/ahb_err_inj_test.sv#L8)) (*) | 1 active master / 1 active slave | helper | Slave VIP trả ERROR hai chu kỳ cho khoảng 20% số transfer; scoreboard phải báo các phản hồi lỗi, còn checker không được báo vi phạm vì đây là phản hồi hợp lệ. |
| `ahb_rtl_error_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L45)) (*) | 1 active master | helper + `incr_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L186)) | Dùng vùng 0xF080–0xF0FF của `ahb_slave_mem` ([ahb/rtl/ahb_slave_mem.sv](../ahb/rtl/ahb_slave_mem.sv#L4)), nơi RTL trả ERROR hai chu kỳ, để kiểm tra master huỷ pha địa chỉ đang chờ, phát lại transfer độc lập và kết thúc burst bị lỗi. |
| `ahb_random_burst_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L8)) | 1 active master | `ahb_random_burst_seq` ([ahb/sv/seq_lib/ahb_random_burst_seq.sv](../ahb/sv/seq_lib/ahb_random_burst_seq.sv#L11)) | Burst ngẫu nhiên có BUSY, chạy với nhiều seed; mặc định trên `ahb_slave_mem` ([ahb/rtl/ahb_slave_mem.sv](../ahb/rtl/ahb_slave_mem.sv#L4)), hoặc trên slave VIP chủ động có chu kỳ chờ khi chạy với `+VIP_SLAVE_ACTIVE`. |
| `ahb_cb_err_inj_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L58)) (*) | 1 active master / 1 active slave | `incr_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L186)) + callback | Dùng callback của driver master để tiêm ba loại vi phạm: địa chỉ lệch một byte, đổi HADDR khi pha địa chỉ đang bị chờ, và đổi HSIZE giữa burst; checker phải phát hiện cả ba. |
| `ahb_slave_seq_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L199)) (*) | 1 active master / 1 active slave | `ahb_slave_error_seq` ([ahb/sv/seq_lib/ahb_slave_seq_lib.sv](../ahb/sv/seq_lib/ahb_slave_seq_lib.sv#L36)) + helper | Phản hồi của slave VIP cho từng transfer được chọn bởi `ahb_slave_error_seq` ([ahb/sv/seq_lib/ahb_slave_seq_lib.sv](../ahb/sv/seq_lib/ahb_slave_seq_lib.sv#L36)), kể cả ERROR và chu kỳ chờ. |
| `ahb_slave_cb_err_inj_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L336)) (*) | 1 active master / 1 active slave | helper + callback slave | Dùng callback của driver slave để tiêm vi phạm ở phía slave và kiểm tra checker phát hiện. |
| `ahb_locked_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L241)) | 1 active master / 1 active slave | `ahb_burst_seq` ([ahb/sv/seq_lib/ahb_master_seq_lib.sv](../ahb/sv/seq_lib/ahb_master_seq_lib.sv#L255)) | Kiểm tra truyền khoá: chuỗi read-modify-write với HMASTLOCK, sau đó một transfer không khoá phải có một chu kỳ IDLE xen giữa. |
| `ahb_ral_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L105)) | 1 active master / 1 active slave | `vip_ral_suite_seq` ([common/vip_test_reg_block.svh](../common/vip_test_reg_block.svh#L78)) | Kiểm tra lớp thanh ghi (RAL) qua AHB với bộ nhớ của slave VIP có chu kỳ chờ ngẫu nhiên: giá trị reset, bit bash, ghi/đọc so mirror. |
| `ahb_reset_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L146)) | 1 active master / 1 active slave | `ahb_random_burst_seq` ([ahb/sv/seq_lib/ahb_random_burst_seq.sv](../ahb/sv/seq_lib/ahb_random_burst_seq.sv#L11)) + helper | Reset bus giữa lúc có lưu lượng; các giao dịch bị cắt ngang được huỷ đúng cách và sau reset các lần ghi/đọc mới vẫn được kiểm tra đúng. |
| `ahb_perf_check_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L86)) | 1 active master / 1 active slave | helper + `ahb_master_incr_burst_seq` | Kiểm định bộ đo hiệu năng: slave của VIP chèn đúng 0, 1 rồi 3 chu kỳ chờ; ở mỗi mức, 8 transfer đơn và 2 burst INCR8 mỗi chiều, rồi so số giao dịch, byte, latency, chu kỳ kẹt và chu kỳ bận với giá trị tính bằng công thức. |
| `ahb_multi_slave_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L7)) | 1 active master / 2 active slave | `ahb_random_burst_seq` ([ahb/sv/seq_lib/ahb_random_burst_seq.sv](../ahb/sv/seq_lib/ahb_random_burst_seq.sv#L11)) | Burst ngẫu nhiên có BUSY trải trên hai slave VIP đặt sau bộ giải mã địa chỉ; cả hai chèn chu kỳ chờ nên master phải bám HREADYOUT của đúng slave sở hữu pha dữ liệu. |
| `ahb_multi_ral_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L52)) | 1 active master / 2 active slave | `vip_ral_suite_seq` ([common/vip_test_reg_block.svh](../common/vip_test_reg_block.svh#L78)) | Kiểm tra lớp thanh ghi trên hệ hai slave, với khối thanh ghi nằm ở slave 1. |

---

## AXI

### Sequence

| Sequence | Ý nghĩa |
|:---|:---|
| `axi_master_write_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L23)) / `axi_master_read_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L100)) | Một giao dịch ghi đầy đủ (AW, các beat W, B) với địa chỉ, ID, độ dài, kích thước, loại burst và thuộc tính cho trước. Bản đọc `axi_master_read_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L100)) có thêm `chk_data` / `chk_resp` để tự kiểm tra. |
| `axi_master_write_read_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L186)) | Ghi một burst rồi đọc lại và so sánh các byte đã ghi, kể cả với burst FIXED (mọi beat đọc phải bằng beat ghi cuối cùng). |
| `axi_lite_write_seq` ([axi/sv/seq_lib/axi_lite_seq.sv](../axi/sv/seq_lib/axi_lite_seq.sv#L7)) / `axi_lite_read_seq` ([axi/sv/seq_lib/axi_lite_seq.sv](../axi/sv/seq_lib/axi_lite_seq.sv#L19)) / `axi_lite_wr_rd_seq` ([axi/sv/seq_lib/axi_lite_seq.sv](../axi/sv/seq_lib/axi_lite_seq.sv#L39)) | Các truy cập AXI4-Lite một beat theo word. `axi_lite_wr_rd_seq` ([axi/sv/seq_lib/axi_lite_seq.sv](../axi/sv/seq_lib/axi_lite_seq.sv#L39)) ghi giá trị ngẫu nhiên vào N thanh ghi rồi đọc lại và so sánh. |
| `axi_master_sanity_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L222)) | Ghi rồi đọc lại một word và một burst INCR4, có tự kiểm tra. |
| `axi_master_ooo_seq` ([axi/sv/seq_lib/axi_ooo_seq.sv](../axi/sv/seq_lib/axi_ooo_seq.sv#L6)) | Khởi chạy song song ba lệnh ghi để driver đẩy lệnh AW và dữ liệu W độc lập, tạo nhiều giao dịch đang chờ cùng lúc. |
| `axi_wrap_seq` ([axi/sv/seq_lib/axi_wrap_seq.sv](../axi/sv/seq_lib/axi_wrap_seq.sv#L6)) | Burst WRAP 2, 4, 8 hoặc 16 beat với beat 1–4 byte, ghi dữ liệu ngẫu nhiên rồi đọc lại để scoreboard kiểm tra. |
| `axi_unaligned_narrow_seq` ([axi/sv/seq_lib/axi_unaligned_narrow_seq.sv](../axi/sv/seq_lib/axi_unaligned_narrow_seq.sv#L9)) | Ghi rồi đọc lại các dạng burst đặc biệt: FIXED, WRAP vượt qua biên quay vòng, INCR hẹp với byte lane đổi theo từng beat và INCR bắt đầu không căn, sau đó đọc lại toàn độ rộng. |
| `axi_exclusive_seq` ([axi/sv/seq_lib/axi_exclusive_seq.sv](../axi/sv/seq_lib/axi_exclusive_seq.sv#L8)) | Đọc độc quyền rồi ghi độc quyền giá trị cộng thêm 1, mô phỏng một thao tác read-modify-write nguyên tử kiểu spinlock; mong đợi EXOKAY cho cả hai. |
| `axi_random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L15)) | Sinh lưu lượng AXI4 ngẫu nhiên: burst FIXED/INCR/WRAP, mọi kích thước, địa chỉ không căn, ID và thuộc tính ngẫu nhiên, nhiều giao dịch đang chờ. Các knob `bases`, `narrow_en`, `full_strb`, `wrap_en`, `fixed_en` giới hạn lưu lượng theo những gì thiết kế chấp nhận. |
| `axi_slave_response_seq` ([axi/sv/seq_lib/axi_slave_seq_lib.sv](../axi/sv/seq_lib/axi_slave_seq_lib.sv#L10)) / `axi_slave_error_seq` ([axi/sv/seq_lib/axi_slave_seq_lib.sv](../axi/sv/seq_lib/axi_slave_seq_lib.sv#L37)) | Chạy trên slave chủ động của VIP: trả OKAY sau một số chu kỳ chờ. Bản `axi_slave_error_seq` ([axi/sv/seq_lib/axi_slave_seq_lib.sv](../axi/sv/seq_lib/axi_slave_seq_lib.sv#L37)) trả SLVERR hoặc DECERR theo tỷ lệ. |
| `axi_vseq_sanity` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L26)), `axi_vseq_exclusive` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L77)), `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)) | Các virtual sequence của AXI VIP: sanity, exclusive, và `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)) chạy toàn bộ thư viện trong một khối 4 KB. |

Base test: `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)): base test của AXI VIP: env, helper, knob, RAL; `axi_vip_base_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L7)): VIP-to-VIP trên tb_vip: slave agent chủ động; `axi_generic_test_m` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L21)): lớp nền của các test dựng sẵn (mixin); `axi_generic_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L76)): lớp nền generic trên `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)).

### Test

| Test | VIP: master / slave | Sequence / helper | Ý nghĩa |
|:---|:---|:---|:---|
| `axi_smoke_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L101)) | N active master | `axi_master_write_read_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L186)) | Ghi rồi đọc lại một word và một burst INCR4 tại `addr_lo`, có tự kiểm tra. |
| `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) | N active master | `random_bursts` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L42)) → `axi_random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L15)) | Chạy burst ngẫu nhiên đồng thời trên mọi master chủ động; mỗi master dùng một phần riêng của từng cửa sổ bộ nhớ. |
| `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) | N active master | `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)) | Chạy `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)): ghi/đọc tự so sánh, mẫu toàn 1 và toàn 0, INCR8, WRAP4, transfer hẹp và 40 giao dịch ngẫu nhiên. |
| `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) | N active master | `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)) + `random_bursts` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L42)) | Tải nặng: chạy regression vseq rồi 400 burst ngẫu nhiên tới 64 beat với 16 ID. Master giữ BREADY/RREADY thấp 40% số chu kỳ và chèn khoảng trống WVALID; slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và thỉnh thoảng hạ WREADY. |
| `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) | N active master | `random_bursts` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L42)) | Chạy burst ngẫu nhiên trong khi slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch; scoreboard coi đây là lỗi được mong đợi. |
| `axi_sanity_test` ([axi/tests/axi_sanity_test.sv](../axi/tests/axi_sanity_test.sv#L4)) | 1 active master | `axi_vseq_sanity` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L26)) | Sanity: ghi rồi đọc lại một word và một burst INCR4. Chạy cả trên `tb_top` với `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)) RTL và trên `tb_vip` ([axi/tb/tb_vip.sv](../axi/tb/tb_vip.sv#L18)) với slave VIP chủ động. |
| `axi_rtl_test` ([axi/tests/axi_rtl_test.sv](../axi/tests/axi_rtl_test.sv#L4)) | 1 active master | `axi_vseq_sanity` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L26)) | Cùng nội dung như `axi_sanity_test` ([axi/tests/axi_sanity_test.sv](../axi/tests/axi_sanity_test.sv#L4)) nhưng chỉ chạy trên `tb_top`, nơi `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)) RTL trả lời còn slave agent của VIP chỉ giám sát. |
| `axi_ooo_test` ([axi/tests/axi_ooo_test.sv](../axi/tests/axi_ooo_test.sv#L4)) | 1 active master | `axi_master_ooo_seq` ([axi/sv/seq_lib/axi_ooo_seq.sv](../axi/sv/seq_lib/axi_ooo_seq.sv#L6)) | Khởi chạy song song nhiều lệnh ghi để kiểm tra master xử lý đúng nhiều giao dịch đang chờ. |
| `axi_mixed_burst_test` ([axi/tests/axi_mixed_burst_test.sv](../axi/tests/axi_mixed_burst_test.sv#L32)) | 1 active master | sanity + wrap + exclusive + ooo | Gộp các kịch bản chính trong một lần chạy: sanity, burst WRAP, truy cập độc quyền và nhiều giao dịch đang chờ. |
| `axi_exclusive_test` ([axi/tests/axi_exclusive_test.sv](../axi/tests/axi_exclusive_test.sv#L4)) | 1 active master | `axi_vseq_exclusive` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L77)) | Kiểm tra truy cập độc quyền (exclusive read rồi exclusive write) qua `axi_vseq_exclusive` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L77)). |
| `axi_lite_test` ([axi/tests/axi_lite_test.sv](../axi/tests/axi_lite_test.sv#L4)) | 1 active master | `axi_lite_wr_rd_seq` ([axi/sv/seq_lib/axi_lite_seq.sv](../axi/sv/seq_lib/axi_lite_seq.sv#L39)) | Kiểm tra chế độ AXI4-Lite: ghi một loạt thanh ghi rồi đọc lại và so sánh. |
| `axi_unaligned_narrow_test` ([axi/tests/axi_unaligned_narrow_test.sv](../axi/tests/axi_unaligned_narrow_test.sv#L4)) | 1 active master | `axi_unaligned_narrow_seq` ([axi/sv/seq_lib/axi_unaligned_narrow_seq.sv](../axi/sv/seq_lib/axi_unaligned_narrow_seq.sv#L9)) | Kiểm tra các dạng burst đặc biệt: FIXED, WRAP vượt biên, INCR hẹp và INCR bắt đầu không căn, rồi đọc lại toàn độ rộng. |
| `axi_random_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L10)) | 1 active master | `axi_random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L15)) | Burst ngẫu nhiên FIXED/INCR (tới 64 beat)/WRAP, transfer hẹp và không căn, ID và thuộc tính ngẫu nhiên, nhiều giao dịch đang chờ. Trên `tb_vip` ([axi/tb/tb_vip.sv](../axi/tb/tb_vip.sv#L18)), slave còn trả lời không theo thứ tự và xen kẽ dữ liệu đọc, master có back-pressure trên kênh B/R. Chạy với nhiều seed. |
| `axi_random_top_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L46)) | 1 active master | `axi_random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L15)) | Cùng lưu lượng như `axi_random_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L10)) nhưng đặt ở 4 KB cuối của không gian địa chỉ (từ 0xFFFF_F000), để kiểm tra các địa chỉ cao. |
| `axi_err_inj_test` ([axi/tests/axi_err_inj_test.sv](../axi/tests/axi_err_inj_test.sv#L27)) (*) | 1 active master | `axi_master_write_seq` ([axi/sv/seq_lib/axi_master_base_seq.sv](../axi/sv/seq_lib/axi_master_base_seq.sv#L23)) + callback | Callback của driver master tiêm một WLAST đến sớm vào lệnh ghi thứ ba; checker phải báo `WLAST_POSITION`. |
| `axi_buggy_ram_test` ([axi/tests/axi_buggy_ram_test.sv](../axi/tests/axi_buggy_ram_test.sv#L60)) (*) | 1 active master | `axi_buggy_ram_seq` ([axi/tests/axi_buggy_ram_test.sv](../axi/tests/axi_buggy_ram_test.sv#L15)) | Chạy trên `axi_ram_buggy` ([axi/tb/axi_ram_buggy.sv](../axi/tb/axi_ram_buggy.sv#L4)) (`+AXI_DUT=BUGGY`) một loạt truy cập thường gặp: đọc đơn và đọc burst trong vùng 0x100, ghi một phần word bằng WSTRB, ghi vào vùng 0x300 và 0x500. VIP phải báo đủ bốn lỗi của RAM: dữ liệu đọc hỏng, WSTRB bị bỏ qua, SLVERR không có lý do và BVALID bị hạ trước BREADY. |
| `axi_vip_ooo_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L39)) | 1 active master / 1 active slave | helper write / read | Slave VIP trả lời không theo thứ tự và xen kẽ dữ liệu đọc; tám lệnh đọc với ID khác nhau chạy đồng thời, thêm hai lệnh cùng ID để kiểm tra thứ tự trong cùng ID. |
| `axi_vip_exclusive_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L86)) | 1 active master / 1 active slave | helper | Kiểm tra truy cập độc quyền cả trường hợp thành công lẫn thất bại (có một lệnh ghi thường xen vào giữa), và bộ nhớ không bị cập nhật khi exclusive thất bại. |
| `axi_vip_err_resp_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L116)) (*) | 1 active master / 1 active slave | helper | Slave VIP trả SLVERR cho lệnh ghi và làm hỏng dữ liệu đọc; scoreboard phải báo cả hai loại lỗi. |
| `axi_vip_slave_cb_err_inj_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L160)) (*) | 1 active master / 1 active slave | helper + callback slave | Dùng callback của driver slave để tiêm vi phạm ở phía slave và kiểm tra checker phát hiện. |
| `axi_vip_outstanding_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L10)) | 1 active master / 1 active slave | sequence trong test | Master giới hạn 6 lệnh ghi và 6 lệnh đọc đang chờ; slave trả lời không theo thứ tự, xen kẽ dữ liệu và trễ 0–12 chu kỳ, với 32 lệnh ghi và 32 lệnh đọc trên 8 ID chạy đồng thời. |
| `axi_vip_slave_seq_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L194)) (*) | 1 active master / 1 active slave | `random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L17)) + `axi_slave_error_seq` ([axi/sv/seq_lib/axi_slave_seq_lib.sv](../axi/sv/seq_lib/axi_slave_seq_lib.sv#L37)) | Phản hồi của slave VIP cho từng giao dịch được chọn bởi `axi_slave_error_seq` ([axi/sv/seq_lib/axi_slave_seq_lib.sv](../axi/sv/seq_lib/axi_slave_seq_lib.sv#L37)) trong lúc master chạy lưu lượng ngẫu nhiên. |
| `axi_vip_ral_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L73)) | 1 active master / 1 active slave | `vip_ral_suite_seq` ([common/vip_test_reg_block.svh](../common/vip_test_reg_block.svh#L78)) | Kiểm tra lớp thanh ghi (RAL) qua AXI với bộ nhớ của slave VIP làm đích: giá trị reset, bit bash, ghi/đọc ngẫu nhiên và so với mirror. |
| `axi_vip_ral_corrupt_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L107)) (*) | 1 active master / 1 active slave | `vip_ral_suite_seq` ([common/vip_test_reg_block.svh](../common/vip_test_reg_block.svh#L78)) | Kiểm tra theo chiều ngược của RAL: slave bắt đầu làm hỏng dữ liệu đọc sau 40 lần đọc, và bit bash, kiểm tra mirror cùng scoreboard đều phải báo lỗi. |
| `axi_vip_reset_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L134)) | 1 active master / 1 active slave | `random_burst_seq` ([axi/sv/seq_lib/axi_random_burst_seq.sv](../axi/sv/seq_lib/axi_random_burst_seq.sv#L17)) + write / read | Reset bus giữa lúc có lưu lượng; các giao dịch dở dang được huỷ đúng cách và sau reset các lần ghi/đọc mới vẫn được kiểm tra đúng. |
| `axi_vip_perf_check_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L206)) | 1 active master / 1 active slave | helper `write_reg` / `read_reg`, `wr_burst` / `rd_burst` | Kiểm định bộ đo hiệu năng: slave của VIP trễ 0, 1 rồi 3 chu kỳ; ở mỗi mức, 8 giao dịch một beat và 2 burst INCR4 mỗi chiều, rồi so số giao dịch, byte, chu kỳ bận và phần tăng latency đọc với giá trị tính bằng công thức. |
| `axi_vip_lite_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L236)) (*) | 1 active master / 1 active slave | `axi_random_burst_seq` + `axi_slave_error_seq` | Môi trường AXI4-Lite giữa master và slave của VIP: 300 giao dịch một beat với mọi giá trị AxPROT và strobe đủ, thưa hoặc rỗng; slave sequence trả OKAY, SLVERR hoặc DECERR. Test đo covergroup `cg_axi_lite` và mong đợi scoreboard báo các phản hồi lỗi (`SCB_RESP`). |

---

## Testbench top của ba VIP

Cột "Test" liệt kê các test regression chạy trên top đó (`+plusarg` nếu có; † = chạy với mọi seed của `-Seeds`).

### APB

| Module | Mô tả | Test |
|:---|:---|:---|
| `tb_apb_chk_selftest` ([apb/tb/apb_checker_selftest.sv](../apb/tb/apb_checker_selftest.sv#L11)) | Testbench tự kiểm của checker APB và SVA: không dùng agent mà tạo trực tiếp wave mô phỏng APB, vài transfer hợp lệ rồi mỗi quy tắc một kịch bản vi phạm đúng quy tắc đó; một checker thứ hai cấu hình APB3 và độ rộng bus không hợp lệ, cùng kiểm tra âm cho lần đọc lỗi trả PRDATA không xác định. | `apb_checker_selftest` ([apb/tb/apb_checker_selftest.sv](../apb/tb/apb_checker_selftest.sv#L112)) |
| `apb_slave_buggy` ([apb/tb/apb_slave_buggy.sv](../apb/tb/apb_slave_buggy.sv#L4)) | Slave APB RTL có cài lỗi có chủ đích, dùng để minh hoạ VIP phát hiện lỗi. |  |
| `apb_slave_mem` ([apb/tb/apb_slave_mem.sv](../apb/tb/apb_slave_mem.sv#L6)) | Mô hình bộ nhớ slave APB đơn giản, làm DUT mặc định cho testbench độc lập. |  |
| `tb_top` ([apb/tb/tb_top.sv](../apb/tb/tb_top.sv#L19)) | Testbench độc lập của APB VIP: tạo clock, reset và interface, nối `apb_slave_mem` ([apb/tb/apb_slave_mem.sv](../apb/tb/apb_slave_mem.sv#L6)) hoặc `apb_slave_buggy` ([apb/tb/apb_slave_buggy.sv](../apb/tb/apb_slave_buggy.sv#L4)); các test VIP-to-VIP tắt RTL và bật slave VIP chủ động. | `apb_active_slave_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L278)), `apb_addr_sweep_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L166)), `apb_back2back_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L144)), `apb_burst_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L105)), `apb_buggy_slave_test` ([apb/tests/apb_buggy_slave_test.sv](../apb/tests/apb_buggy_slave_test.sv#L6)), `apb_random_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L123)), `apb_random_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L123)) †, `apb_regression_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L185)), `apb_sanity_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L80)), `apb_vip_cb_err_inj_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L29)), `apb_vip_master_error_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L52)), `apb_vip_perf_check_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L141)), `apb_vip_ral_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L69)), `apb_vip_reset_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L105)) `+VIP_RESET_AT=3003` †, `apb_vip_sanity_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L21)), `apb_vip_slave_cb_err_inj_test` ([apb/tests/apb_feature_tests.sv](../apb/tests/apb_feature_tests.sv#L174)), `apb_vip_slave_error_test` ([apb/tests/apb_vip_test.sv](../apb/tests/apb_vip_test.sv#L92)) |

### AHB

| Module | Mô tả | Test |
|:---|:---|:---|
| `tb_ahb_chk_selftest` ([ahb/tb/ahb_checker_selftest.sv](../ahb/tb/ahb_checker_selftest.sv#L12)) | Testbench tự kiểm của checker AHB và SVA: tạo wave mô phỏng AHB theo từng chu kỳ, mỗi quy tắc một kịch bản vi phạm; một checker thứ hai cấu hình như bus phía slave của interconnect nhiều lớp (kết thúc burst sớm hợp lệ) với độ rộng bus không hợp lệ. | `ahb_checker_selftest` ([ahb/tb/ahb_checker_selftest.sv](../ahb/tb/ahb_checker_selftest.sv#L52)) |
| `tb_ahb_multi` ([ahb/tb/tb_ahb_multi.sv](../ahb/tb/tb_ahb_multi.sv#L11)) | Hệ AHB gồm một master VIP và hai slave VIP đặt sau bộ giải mã địa chỉ (HADDR[12] chọn slave), mỗi slave có interface riêng. | `ahb_multi_ral_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L52)), `ahb_multi_ral_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L52)) (128 bit), `ahb_multi_slave_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L7)) †, `ahb_multi_slave_test` ([ahb/tests/ahb_multi_slave_test.sv](../ahb/tests/ahb_multi_slave_test.sv#L7)) † (128 bit) |
| `tb_top` ([ahb/tb/tb_top.sv](../ahb/tb/tb_top.sv#L21)) | Testbench độc lập của AHB VIP: DUT mặc định là `ahb_slave_mem` ([ahb/rtl/ahb_slave_mem.sv](../ahb/rtl/ahb_slave_mem.sv#L4)) (vùng 0xF080–0xF0FF trả ERROR hai chu kỳ), `ahb_slave_buggy` ([ahb/rtl/ahb_slave_buggy.sv](../ahb/rtl/ahb_slave_buggy.sv#L1)) dùng cho các test phát hiện lỗi; một số test và `+VIP_SLAVE_ACTIVE` chuyển sang chế độ VIP-to-VIP. | `ahb_active_slave_test` ([ahb/tests/ahb_active_slave_test.sv](../ahb/tests/ahb_active_slave_test.sv#L6)), `ahb_active_slave_wait_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L7)), `ahb_addr_sweep_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L128)), `ahb_buggy_slave_test` ([ahb/tests/ahb_buggy_slave_test.sv](../ahb/tests/ahb_buggy_slave_test.sv#L4)), `ahb_cb_err_inj_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L58)), `ahb_wrap_1kb_test` ([ahb/tests/ahb_wrap_1kb_test.sv](../ahb/tests/ahb_wrap_1kb_test.sv#L4)), `ahb_err_inj_test` ([ahb/tests/ahb_err_inj_test.sv](../ahb/tests/ahb_err_inj_test.sv#L8)), `ahb_locked_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L241)), `ahb_perf_check_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L86)), `ahb_ral_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L105)), `ahb_random_burst_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L8)) `+VIP_SLAVE_ACTIVE` †, `ahb_random_burst_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L8)) †, `ahb_regression_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L202)), `ahb_reset_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L146)) `+VIP_RESET_AT=2003` †, `ahb_rtl_error_test` ([ahb/tests/ahb_extra_tests.sv](../ahb/tests/ahb_extra_tests.sv#L45)), `ahb_sanity_test` ([ahb/tests/ahb_sanity_test.sv](../ahb/tests/ahb_sanity_test.sv#L6)), `ahb_single_rw_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L172)), `ahb_slave_cb_err_inj_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L336)), `ahb_slave_seq_test` ([ahb/tests/ahb_feature_tests.sv](../ahb/tests/ahb_feature_tests.sv#L199)) |

### AXI

| Module | Mô tả | Test |
|:---|:---|:---|
| `tb_axi_chk_selftest` ([axi/tb/axi_checker_selftest.sv](../axi/tb/axi_checker_selftest.sv#L79)) | Testbench tự kiểm của checker AXI4 / AXI4-Lite và SVA: tạo wave mô phỏng trên một bus AXI4 và một bus AXI4-Lite, mỗi quy tắc một kịch bản vi phạm, các lệnh dở dang ở cuối test cho quy tắc kiểm tra cuối mô phỏng, và kiểm tra âm cho exclusive access hợp lệ. | `axi_checker_selftest` ([axi/tb/axi_checker_selftest.sv](../axi/tb/axi_checker_selftest.sv#L203)) |
| `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)) | Bộ nhớ slave AXI4 chuẩn, làm DUT tham chiếu cho testbench AXI độc lập. |  |
| `axi_ram_buggy` ([axi/tb/axi_ram_buggy.sv](../axi/tb/axi_ram_buggy.sv#L4)) | RAM AXI có cài lỗi có chủ đích, dùng để minh hoạ VIP phát hiện lỗi. |  |
| `tb_top` ([axi/tb/tb_top.sv](../axi/tb/tb_top.sv#L25)) | Testbench độc lập của AXI VIP: hai slave RTL `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)) và `axi_ram_buggy` ([axi/tb/axi_ram_buggy.sv](../axi/tb/axi_ram_buggy.sv#L4)) dùng chung đầu vào bus, đầu ra được chọn theo plusarg (`+AXI_DUT=BUGGY`). | `axi_buggy_ram_test` ([axi/tests/axi_buggy_ram_test.sv](../axi/tests/axi_buggy_ram_test.sv#L60)) `+AXI_DUT=BUGGY`, `axi_mixed_burst_test` ([axi/tests/axi_mixed_burst_test.sv](../axi/tests/axi_mixed_burst_test.sv#L32)), `axi_err_inj_test` ([axi/tests/axi_err_inj_test.sv](../axi/tests/axi_err_inj_test.sv#L27)), `axi_exclusive_test` ([axi/tests/axi_exclusive_test.sv](../axi/tests/axi_exclusive_test.sv#L4)), `axi_lite_test` ([axi/tests/axi_lite_test.sv](../axi/tests/axi_lite_test.sv#L4)), `axi_ooo_test` ([axi/tests/axi_ooo_test.sv](../axi/tests/axi_ooo_test.sv#L4)), `axi_random_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L10)) †, `axi_random_top_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L46)) †, `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)), `axi_rtl_test` ([axi/tests/axi_rtl_test.sv](../axi/tests/axi_rtl_test.sv#L4)), `axi_sanity_test` ([axi/tests/axi_sanity_test.sv](../axi/tests/axi_sanity_test.sv#L4)), `axi_unaligned_narrow_test` ([axi/tests/axi_unaligned_narrow_test.sv](../axi/tests/axi_unaligned_narrow_test.sv#L4)) |
| `tb_vip` ([axi/tb/tb_vip.sv](../axi/tb/tb_vip.sv#L18)) | Testbench VIP-to-VIP: master AXI của VIP nối thẳng với slave AXI chủ động của VIP, không có RTL. | `axi_mixed_burst_test` ([axi/tests/axi_mixed_burst_test.sv](../axi/tests/axi_mixed_burst_test.sv#L32)) `+VIP_SLAVE_ACTIVE`, `axi_random_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L10)) `+VIP_SLAVE_ACTIVE` †, `axi_random_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L10)) `+VIP_SLAVE_ACTIVE` † (128 bit), `axi_random_top_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L46)) `+VIP_SLAVE_ACTIVE` †, `axi_random_top_test` ([axi/tests/axi_random_test.sv](../axi/tests/axi_random_test.sv#L46)) `+VIP_SLAVE_ACTIVE` † (128 bit), `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) `+VIP_SLAVE_ACTIVE`, `axi_sanity_test` ([axi/tests/axi_sanity_test.sv](../axi/tests/axi_sanity_test.sv#L4)) `+VIP_SLAVE_ACTIVE`, `axi_unaligned_narrow_test` ([axi/tests/axi_unaligned_narrow_test.sv](../axi/tests/axi_unaligned_narrow_test.sv#L4)) `+VIP_SLAVE_ACTIVE`, `axi_vip_err_resp_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L116)), `axi_vip_exclusive_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L86)), `axi_vip_lite_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L236)), `axi_vip_ooo_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L39)), `axi_vip_outstanding_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L10)) †, `axi_vip_perf_check_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L206)), `axi_vip_ral_corrupt_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L107)), `axi_vip_ral_corrupt_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L107)) (128 bit), `axi_vip_ral_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L73)), `axi_vip_ral_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L73)) (128 bit), `axi_vip_reset_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L134)) `+VIP_RESET_AT=2003` †, `axi_vip_slave_cb_err_inj_test` ([axi/tests/axi_vip_tests.sv](../axi/tests/axi_vip_tests.sv#L160)), `axi_vip_slave_seq_test` ([axi/tests/axi_feature_tests.sv](../axi/tests/axi_feature_tests.sv#L194)) |

## Hệ thống AMBA (`amba/`)

### Testbench top và module phụ

| Module | Mô tả |
|:---|:---|
| `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) | Hệ SoC minh hoạ: nhiều master và slave của cả ba giao thức nối với nhau bằng RTL của bên thứ ba (crossbar, interconnect, các cầu nối), RTL giữ nguyên như bản gốc. |
| `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) | Chuỗi cầu nối: master AXI của VIP đi qua cầu nối AXI→AHB của KasuganoSoraaa, rồi cầu nối AHB→APB của Roa Logic, tới một bộ nhớ APB dạng RTL. |
| `amba_xil_soc_tb` ([amba/tb/amba_xil_soc_tb.sv](../amba/tb/amba_xil_soc_tb.sv#L8)) | Hệ SoC minh hoạ thứ hai, dựng hoàn toàn từ IP của Xilinx Vivado ở dạng RTL. |
| `axi2ahb_kasugano_wrap` ([amba/tb/axi2ahb_kasugano_wrap.sv](../amba/tb/axi2ahb_kasugano_wrap.sv#L6)) | Lớp nối testbench quanh cầu nối AXI→AHB của KasuganoSoraaa: đường dữ liệu 64 bit, phía AHB theo AMBA 2 (HBUSREQ/HGRANT, HRESP 2 bit). |
| `apb_mem_slave` ([amba/rtl/apb_mem_slave.sv](../amba/rtl/apb_mem_slave.sv#L7)) | Slave bộ nhớ APB đơn giản dạng RTL: trả PREADY, PRDATA từ một bộ nhớ nhỏ. |

### Test

| Test | Top | VIP: master / slave | Mô tả |
|:---|:---|:---|:---|
| `amba_system_test` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L66)) | `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) | 1 active master | Chạy trên chuỗi cầu nối AXI → AHB → APB: ghi một word rồi đọc lại qua cả hai cầu nối, sau đó chạy lưu lượng ngẫu nhiên; scoreboard hệ thống so dữ liệu từ đầu AXI tới bộ nhớ APB. |
| `amba_fault_test` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L95)) (*) | `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) `+AMBA_FAULT=PSTRB`, `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) `+AMBA_FAULT=PWDATA` | 1 active master | Test đột biến cho các checker của hệ (`+AMBA_FAULT=PSTRB` hoặc `PWDATA`): testbench cố ý làm sai PSTRB hoặc dữ liệu phía sau monitor APB, và test chỉ đạt khi đúng các kiểm tra mong đợi phát hiện ra. |
| `amba_bridge_burst_test` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L119)) (*) | `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) | 1 active master | Ghi một burst INCR4 từ master AXI qua chuỗi cầu nối tới bộ nhớ APB. Các beat tới được bộ nhớ nhưng cầu nối AXI→AHB không bao giờ trả phản hồi B: checker báo `B_RESP_TIMEOUT`, còn scoreboard hệ thống thấy các lệnh ghi ở bộ nhớ không ứng với lệnh ghi nào đã hoàn tất (`SYS_WR_SPURIOUS`). |
| `amba_bridge_resp_test` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L167)) (*) | `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) | 1 active master | Đọc và ghi vào địa chỉ ngoài dải của bộ nhớ APB, nơi bộ nhớ trả PSLVERR và cầu nối AHB→APB chuyển thành ERROR. Cầu nối AXI→AHB trả mã ERROR này về master AXI dưới dạng EXOKAY, nên checker báo `BRESP_EXOKAY_MATCH` / `RRESP_EXOKAY_MATCH` và scoreboard hệ thống thấy phản hồi lỗi của slave bị mất trên đường về (`SYS_ERR_LOST`). |
| `amba_bridge_wstrb_test` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L147)) (*) | `amba_tb_top` ([amba/tb/amba_tb_top.sv](../amba/tb/amba_tb_top.sv#L8)) | 1 active master | Ghi một word, rồi ghi lại nửa thấp của nó với WSTRB = 0011. Cầu nối AXI→AHB phát lệnh ghi cả word, nên các byte trên tới bộ nhớ APB với giá trị không master nào ghi, và scoreboard hệ thống báo `SYS_WR_SPURIOUS`. |
| `amba_soc_perf_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L71)) | `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) | 3 active master / 3 active slave | Phân tích hiệu năng hệ SoC: burst dài, mỗi CPU bốn luồng đồng thời, 200 giao dịch mỗi master và bộ nhớ AXI chậm; xuất báo cáo hiệu năng toàn hệ và các bảng CSV. |
| `amba_soc_bridge_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L128)) (*) | `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) | 3 active master / 3 active slave | cpu0 ghi một word vào SRAM AHB qua cầu nối AXI→AHB nằm sau interconnect AHB. Lệnh ghi tới được SRAM nhưng phản hồi B không bao giờ quay về: checker báo `B_RESP_TIMEOUT` và scoreboard hệ thống thấy một lệnh ghi ở slave không ứng với lệnh ghi nào đã hoàn tất của master. |
| `amba_soc_fault_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L91)) (*) | `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) `+SOC_FAULT=AWADDR`, `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) `+SOC_FAULT=HRDATA`, `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) `+SOC_FAULT=PSEL` | 3 active master / 3 active slave | Test đột biến của SoC (`+SOC_FAULT=AWADDR`, `HRDATA` hoặc `PSEL`): testbench làm sai địa chỉ ghi tới bộ nhớ AXI, dữ liệu đọc của bộ nhớ AHB, hoặc làm bộ giải mã APB chọn cả `apb_s1` khi truy cập `apb_s0`; scoreboard hệ thống (và với `PSEL` cả quy tắc `APB_PSEL_ONEHOT` của môi trường) phải phát hiện. |
| `amba_xil_soc_perf_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L53)) | `amba_xil_soc_tb` ([amba/tb/amba_xil_soc_tb.sv](../amba/tb/amba_xil_soc_tb.sv#L8)) | 2 active master / 3 active slave | Tải nặng trên SoC Xilinx theo cùng cấu hình với `amba_soc_perf_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L71)) (200 thao tác mỗi master, burst tới 16 beat, bốn luồng ở cpu0, bộ nhớ AXI trả lời sau 2–8 chu kỳ); xuất báo cáo hiệu năng và CSV. |
| `amba_soc_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L6)) | `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) † | 3 active master / 3 active slave | Ba master (hai AXI, một AHB) chạy song song lưu lượng ngẫu nhiên tới bốn slave của hệ SoC, kèm các lần thử địa chỉ ngoài bản đồ; scoreboard hệ thống kiểm tra mọi byte qua bản đồ địa chỉ. |
| `amba_soc_wait_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L52)) | `amba_soc_tb` ([amba/tb/amba_soc_tb.sv](../amba/tb/amba_soc_tb.sv#L10)) † | 3 active master / 3 active slave | Như `amba_soc_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L6)), nhưng mọi slave VIP chèn chu kỳ chờ và các master AXI giữ back-pressure trên kênh phản hồi. |
| `amba_xil_soc_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L6)) | `amba_xil_soc_tb` ([amba/tb/amba_xil_soc_tb.sv](../amba/tb/amba_xil_soc_tb.sv#L8)) † | 2 active master / 3 active slave | Trên hệ SoC dựng từ IP Xilinx: cpu0 và dma chạy song song lưu lượng ngẫu nhiên tới các slave, kèm truy cập ngoài bản đồ địa chỉ. |
| `amba_xil_soc_wait_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L38)) | `amba_xil_soc_tb` ([amba/tb/amba_xil_soc_tb.sv](../amba/tb/amba_xil_soc_tb.sv#L8)) † | 2 active master / 3 active slave | Như `amba_xil_soc_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L6)), nhưng mọi slave VIP chèn chu kỳ chờ và cpu0 giữ back-pressure BREADY/RREADY. |

### Base test, môi trường và sequence

| Class | Mô tả |
|:---|:---|
| `amba_sys_txn` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L8)) | Biểu diễn một transfer dưới dạng danh sách byte, không phụ thuộc giao thức, để scoreboard hệ thống so dữ liệu giữa các cổng khác giao thức. |
| `amba_axi_adapter` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L28)) | Chuyển item của monitor AXI thành `amba_sys_txn` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L8)). |
| `amba_ahb_adapter` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L81)) | Chuyển item của monitor AHB thành `amba_sys_txn` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L8)), mỗi beat một item. |
| `amba_apb_adapter` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L109)) | Chuyển item của monitor APB thành `amba_sys_txn` ([amba/sv/amba_sys_adapters.sv](../amba/sv/amba_sys_adapters.sv#L8)). |
| `amba_sys_base_test` ([amba/sv/amba_sys_base_test.sv](../amba/sv/amba_sys_base_test.sv#L6)) | Base test của mọi test hệ AMBA. Test dẫn xuất khai báo cổng và bản đồ địa chỉ trong `build_system()`, chỉnh cấu hình cổng trong `configure_system()` và chọn lưu lượng trong `run_traffic()`. |
| `amba_port_cfg` ([amba/sv/amba_sys_cfg.sv](../amba/sv/amba_sys_cfg.sv#L11)) | Cấu hình của một cổng trong hệ: giao thức, vai trò (master, slave hay monitor), interface và tham số của agent. |
| `amba_region` ([amba/sv/amba_sys_cfg.sv](../amba/sv/amba_sys_cfg.sv#L62)) | Một vùng của bản đồ địa chỉ: dải địa chỉ và cổng slave sở hữu nó. |
| `amba_sys_cfg` ([amba/sv/amba_sys_cfg.sv](../amba/sv/amba_sys_cfg.sv#L91)) | Mô tả toàn hệ thống: danh sách cổng và bản đồ địa chỉ, là đầu vào để `amba_sys_env` ([amba/sv/amba_sys_env.sv](../amba/sv/amba_sys_env.sv#L24)) tự dựng môi trường. |
| `amba_sys_vsqr` ([amba/sv/amba_sys_env.sv](../amba/sv/amba_sys_env.sv#L8)) | Virtual sequencer của hệ, giữ sequencer của từng cổng (null nếu cổng không có sequencer loại đó). |
| `amba_sys_env` ([amba/sv/amba_sys_env.sv](../amba/sv/amba_sys_env.sv#L24)) | Môi trường của một hệ AMBA mô tả bằng `amba_sys_cfg` ([amba/sv/amba_sys_cfg.sv](../amba/sv/amba_sys_cfg.sv#L91)): với mỗi cổng, dựng env của giao thức tương ứng gồm agent, checker, coverage và bộ đo hiệu năng, rồi nối tất cả vào scoreboard hệ thống. |
| `amba_sys_perf` ([amba/sv/amba_sys_perf.sv](../amba/sv/amba_sys_perf.sv#L18)) | Báo cáo hiệu năng toàn hệ: đo băng thông, latency, độ bận và chu kỳ kẹt ở mọi cổng, kể cả bus trung gian, và chỉ ra điểm nghẽn. |
| `amba_sys_scoreboard` ([amba/sv/amba_sys_scoreboard.sv](../amba/sv/amba_sys_scoreboard.sv#L18)) | Scoreboard end-to-end của hệ, dựa trên bản đồ địa chỉ: so từng byte giữa master và slave mà không phụ thuộc topo (interconnect, cầu nối, số master/slave) hay giao thức. |
| `amba_sys_base_vseq` ([amba/sv/amba_sys_vseq_lib.sv](../amba/sv/amba_sys_vseq_lib.sv#L6)) | Lớp nền của các virtual sequence hệ thống: có helper tra bản đồ địa chỉ và một thao tác ghi/đọc cho mỗi giao thức, dựng từ sequence của ba VIP. |
| `amba_sys_traffic_vseq` ([amba/sv/amba_sys_vseq_lib.sv](../amba/sv/amba_sys_vseq_lib.sv#L141)) | Lưu lượng ngẫu nhiên chạy đồng thời trên mọi master chủ động của hệ, trong các vùng mà master đó được phép truy cập. |
| `amba_soc_bridge_vseq` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L117)) | cpu0 ghi một word vào SRAM AHB đi qua cầu nối AXI→AHB nằm sau interconnect. |
| `amba_soc_sweep_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L167)) | Thí nghiệm thay đổi một yếu tố trên hệ SoC của `amba_soc_perf_test` ([amba/tests/amba_soc_tests.sv](../amba/tests/amba_soc_tests.sv#L71)): số luồng song song của mỗi CPU (`+SOC_STREAMS`), độ trễ của bộ nhớ AXI (`+SOC_MEM_DELAY`) hoặc chu kỳ chờ của slave APB (`+SOC_APB_WAIT`), cùng các tham số `XBAR_S_THREADS`, `XBAR_M_ISSUE`, `BRIDGE_SYNC_DEPTH` của testbench (`vopt -G`); dùng với `scripts/perf_stats.py`, không nằm trong regression. |
| `amba_xil_soc_sweep_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L73)) | Thí nghiệm trên hệ SoC dùng IP Xilinx của `amba_xil_soc_perf_test` ([amba/tests/amba_xil_soc_tests.sv](../amba/tests/amba_xil_soc_tests.sv#L53)): `+XIL_CPU_TARGET=mem|ahb` cho `cpu0` chỉ truy cập một đích; giới hạn outstanding của crossbar đổi qua `vopt -G`; dùng với `scripts/perf_stats.py`, không nằm trong regression. |
| `amba_chain_vseq` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L7)) | Các pha định hướng của chuỗi cầu nối: ghi/đọc lại từng word qua cổng master AXI. |
| `amba_chain_resp_vseq` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L28)) | Truy cập địa chỉ ngoài dải của bộ nhớ APB để nhận phản hồi lỗi. |
| `amba_chain_burst_vseq` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L42)) | Một burst ghi INCR4 qua chuỗi cầu nối. |
| `amba_chain_wstrb_vseq` ([amba/tests/amba_system_test.sv](../amba/tests/amba_system_test.sv#L54)) | Ghi một word, rồi ghi lại nửa thấp của nó với WSTRB = 0011. |

## Bộ benchmark `rtl_demo/` (24 thiết kế)

Mỗi suite có một testbench top, file test và script `run_*.bat`; danh sách test lấy từ dòng `set TESTS=` của script. (*) = test phát hiện lỗi.

#### E_ahb_slave_yadav

Top: `tb_ahb_slave_yadav` ([rtl_demo/sim/E_ahb_slave_yadav/tb_ahb_slave_yadav.sv](../rtl_demo/sim/E_ahb_slave_yadav/tb_ahb_slave_yadav.sv#L21)) — Master AHB của VIP nối với slave AHB-Lite của Sahithi Yadav, một thiết kế mã nguồn mở có lỗi.
Script: [rtl_demo/sim/E_ahb_slave_yadav/run_ahb_slave_yadav.bat](../rtl_demo/sim/E_ahb_slave_yadav/run_ahb_slave_yadav.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_slave_yadav_phase_bug_test` ([rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv](../rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv#L7)) (*) | 1 active master | Ghi một word rồi đọc lại. Slave lấy HWDATA ngay ở pha địa chỉ thay vì pha dữ liệu, nên giá trị lưu khác giá trị đã ghi và scoreboard báo sai lệch. |
| `ahb_slave_yadav_pipeline_crosstalk_test` ([rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv](../rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv#L31)) (*) | 1 active master | Phát hai lệnh ghi liên tiếp trong pipeline AHB rồi đọc lại cả hai địa chỉ. Do slave không lưu địa chỉ của pha trước, dữ liệu lần ghi thứ hai rơi vào địa chỉ lần ghi thứ nhất và scoreboard báo sai lệch. |
| `ahb_slave_yadav_regmap_test` ([rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv](../rtl_demo/sim/E_ahb_slave_yadav/tests/ahb_slave_yadav_tests.sv#L60)) (*) | 1 active master | Ghi rồi đọc lại toàn bộ bản đồ thanh ghi: REG2 (0x08), REG3 (0x0C) và một địa chỉ ngoài bản đồ (0x10, lệnh ghi bị bỏ qua và đọc ra 0). Scoreboard tiếp tục thấy dữ liệu bị lệch do cách slave lấy mẫu HWDATA. |

#### E_apb_slave_dutt

Top: `tb_apb_slave_dutt` ([rtl_demo/sim/E_apb_slave_dutt/tb_apb_slave_dutt.sv](../rtl_demo/sim/E_apb_slave_dutt/tb_apb_slave_dutt.sv#L16)) — Master APB của VIP nối với slave APB của DuttPanchal04, một thiết kế mã nguồn mở có lỗi.
Script: [rtl_demo/sim/E_apb_slave_dutt/run_apb_slave_dutt.bat](../rtl_demo/sim/E_apb_slave_dutt/run_apb_slave_dutt.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_slave_dutt_valid_test` ([rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv](../rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv#L33)) | 1 active master | Ghi và đọc lại ở các địa chỉ hợp lệ 0x10, 0x20, 0x30; thiết kế phải chạy sạch. |
| `apb_slave_dutt_invalid_addr_test` ([rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv](../rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv#L51)) (*) | 1 active master | Truy cập hai địa chỉ ngoài dải là 0x02 và 0xF8, nơi slave phải trả PSLVERR. Checker và SVA thấy PSLVERR bật lên ngoài chu kỳ ACCESS hoàn tất (`PSLVERR_OUTSIDE_ACCESS`), vì slave đưa ra lỗi giải mã quá sớm. |
| `apb_slave_dutt_boundary_test` ([rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv](../rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv#L74)) | 1 active master | Truy cập hai biên của cửa sổ hợp lệ là 0x05 và 0xF1. |
| `apb_slave_dutt_protocol_error_test` ([rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv](../rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv#L108)) (*) | 1 active master | Master của VIP cố ý phát một pha ACCESS không có SETUP đứng trước, qua callback của driver (`APB_INJ_NO_SETUP`), rồi tiếp tục truy cập bình thường. Checker báo vi phạm của master (`PENABLE_SETUP_DEASSERT`); slave nhận ra vi phạm, trả PSLVERR và các truy cập sau đó vẫn đúng. |

Base test: `apb_slave_dutt_base_test` ([rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv](../rtl_demo/sim/E_apb_slave_dutt/tests/apb_slave_dutt_tests.sv#L6)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### E_apb_uart_patra

Top: `tb_apb_uart_patra` ([rtl_demo/sim/E_apb_uart_patra/tb_apb_uart_patra.sv](../rtl_demo/sim/E_apb_uart_patra/tb_apb_uart_patra.sv#L16)) — Master APB của VIP nối với slave UART APB của Divyajyoti Patra, một thiết kế mã nguồn mở có lỗi.
Script: [rtl_demo/sim/E_apb_uart_patra/run_apb_uart_patra.bat](../rtl_demo/sim/E_apb_uart_patra/run_apb_uart_patra.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_uart_patra_reg_access_test` ([rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv](../rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv#L20)) | 1 active master | Truy cập các thanh ghi hợp lệ của UART: TX FIFO, điều khiển và trạng thái. |
| `apb_uart_patra_slverr_oob_test` ([rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv](../rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv#L45)) (*) | 1 active master | Ghi vào thanh ghi trạng thái chỉ đọc (0x08) và vào một địa chỉ ngoài dải (0x10); cả hai trường hợp slave phải trả PSLVERR. Checker thấy PSLVERR được bật từ pha SETUP và giữ sang chu kỳ sau (`PSLVERR_OUTSIDE_ACCESS`, `PSLVERR_BEFORE_PREADY`). |
| `apb_uart_patra_timing_bug_test` ([rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv](../rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv#L70)) | 1 active master | Truy cập liên tiếp thanh ghi điều khiển để kiểm tra định thời của PREADY. |

Base test: `apb_uart_patra_base_test` ([rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv](../rtl_demo/sim/E_apb_uart_patra/tests/apb_uart_patra_tests.sv#L6)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### E_axi_ram_buggy

Top: `tb_axi_ram_buggy` ([rtl_demo/sim/E_axi_ram_buggy/tb_axi_ram_buggy.sv](../rtl_demo/sim/E_axi_ram_buggy/tb_axi_ram_buggy.sv#L19)) — Master AXI của VIP nối với một RAM AXI4 có cài lỗi, dùng để minh hoạ khả năng phát hiện lỗi.
Script: [rtl_demo/sim/E_axi_ram_buggy/run_axi_ram_buggy.bat](../rtl_demo/sim/E_axi_ram_buggy/run_axi_ram_buggy.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_ram_buggy_corruption_test` ([rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv](../rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv#L10)) (*) | 1 active master | Đọc đơn và đọc burst INCR4 trong vùng 0x100–0x1FF sau khi đã ghi dữ liệu đã biết. Dữ liệu đọc về bị đảo bit (XOR) và scoreboard báo `SCB_FAIL`. |
| `axi_ram_buggy_wstrb_test` ([rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv](../rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv#L43)) (*) | 1 active master | Ghi đầy một word, rồi ghi lại chỉ byte 0 bằng WSTRB, sau đó đọc lại. RAM bỏ qua WSTRB nên cả word bị ghi đè và scoreboard báo sai lệch ở các byte không được phép ghi. |
| `axi_ram_buggy_slverr_test` ([rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv](../rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv#L68)) (*) | 1 active master | Ghi vào vùng 0x300–0x3FF và kiểm tra phản hồi B. RAM trả SLVERR cho các lệnh ghi hợp lệ; sequence xác nhận BRESP là SLVERR và scoreboard báo phản hồi lỗi (`SCB_RESP`). |
| `axi_ram_buggy_burst_test` ([rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv](../rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv#L96)) | 1 active master | Ghi rồi đọc lại các burst ở ngoài những vùng địa chỉ bị lỗi; scoreboard kiểm tra từng byte và test phải chạy sạch. |
| `axi_ram_buggy_bvalid_drop_test` ([rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv](../rtl_demo/sim/E_axi_ram_buggy/tests/axi_ram_buggy_tests.sv#L132)) (*) | 1 active master | Ghi vào vùng 0x500–0x5FF trong khi master giữ BREADY thấp một thời gian. RAM hạ BVALID trước khi có BREADY, checker báo `B_STABLE`; vì lệnh ghi không bao giờ hoàn tất, sau 5000 chu kỳ checker báo thêm `B_RESP_TIMEOUT`. |

#### ahb_gpio_efabless

Top: `tb_ahb_gpio_efabless` ([rtl_demo/sim/ahb_gpio_efabless/tb_ahb_gpio_efabless.sv](../rtl_demo/sim/ahb_gpio_efabless/tb_ahb_gpio_efabless.sv#L11)) — Master AHB của VIP nối với GPIO EF_GPIO8_AHBL của Efabless.
Script: [rtl_demo/sim/ahb_gpio_efabless/run_ahb_gpio_efabless.bat](../rtl_demo/sim/ahb_gpio_efabless/run_ahb_gpio_efabless.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_gpio_efabless_basic_test` ([rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv](../rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv#L7)) | 1 active master | Ghi và đọc lại hai thanh ghi DIR (0x08) và DATAO (0x04) của GPIO. |
| `ahb_gpio_efabless_dir_test` ([rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv](../rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv#L26)) | 1 active master | Quét các cấu hình hướng và dữ liệu, rồi đọc thanh ghi đầu vào. |
| `ahb_gpio_efabless_irq_test` ([rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv](../rtl_demo/sim/ahb_gpio_efabless/tests/ahb_gpio_efabless_tests.sv#L46)) | 1 active master | Kiểm tra phần ngắt: mặt nạ, trạng thái thô và trạng thái sau mặt nạ, xoá ngắt và gating clock. |

#### ahb_memory_roalogic

Top: `tb_ahb_memory` ([rtl_demo/sim/ahb_memory_roalogic/tb_ahb_memory.sv](../rtl_demo/sim/ahb_memory_roalogic/tb_ahb_memory.sv#L12)) — Master AHB của VIP nối với SRAM 1RW AHB3-Lite của Roa Logic; bộ nhớ được khởi tạo bằng 0 trong testbench.
Script: [rtl_demo/sim/ahb_memory_roalogic/run_ahb_memory.bat](../rtl_demo/sim/ahb_memory_roalogic/run_ahb_memory.bat) · loại trừ coverage: [rtl_demo/sim/ahb_memory_roalogic/cov_exclude.do](../rtl_demo/sim/ahb_memory_roalogic/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_memory_basic_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L6)) | 1 active master | Ghi rồi đọc lại vài word bằng helper của base test để xác nhận đường truy cập cơ bản. |
| `ahb_memory_sizes_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L23)) | 1 active master | Truy cập byte, halfword và word xen kẽ nhau bằng `ahb_multi_size_seq` ([ahb/sv/seq_lib/ahb_multi_size_seq.sv](../ahb/sv/seq_lib/ahb_multi_size_seq.sv#L8)). |
| `ahb_memory_burst_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L40)) | 1 active master | Ghi rồi đọc lại một burst INCR gồm 4 word. |
| `ahb_memory_rand_xfer_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L83)) | 1 active master | 600 transfer ngẫu nhiên trong cửa sổ 512 byte, gồm SINGLE và INCR hai beat với kích thước byte, halfword, word ở mọi địa chỉ hợp lệ, không có BUSY. Đây là phạm vi mà SRAM xử lý đúng. |
| `ahb_memory_incr_offset_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L112)) (*) | 1 active master | Ghi một burst INCR8 các word đè lên vùng đã có dữ liệu đã biết, rồi đọc lại từng word bằng transfer đơn. Từ beat thứ ba, dữ liệu của mỗi beat rơi vào ô của beat kế tiếp, và scoreboard thấy ô của beat 2 vẫn giữ giá trị cũ. |
| `ahb_memory_wrap_size_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L139)) (*) | 1 active master | Ghi rồi đọc lại các burst WRAP16 word, WRAP4 halfword và WRAP8 byte, mỗi burst bắt đầu giữa khối quay vòng, để kiểm tra địa chỉ quay vòng ở ba kích thước transfer. Beat cuối của mỗi burst ghi đè ô của beat đầu và scoreboard báo sai lệch. |
| `ahb_memory_busy_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L173)) (*) | 1 active master | Ghi các burst INCR hai beat có chu kỳ BUSY xen giữa hai beat (AHB cho phép), rồi đọc lại bằng transfer đơn. Beat SEQ đứng sau BUSY bị ghi vào địa chỉ của beat kế tiếp và scoreboard báo sai lệch. |
| `ahb_memory_vip_rand_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L213)) (*) | 1 active master | Chạy test dựng sẵn `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) của VIP: burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY. Với các burst dài và chu kỳ BUSY, scoreboard thấy dữ liệu bị ghi lệch sang ô kế tiếp, nên test khai báo `SCB_DATA_MISMATCH` là lỗi mong đợi. |
| `ahb_memory_vip_stress_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L214)) (*) | 1 active master | Chạy test dựng sẵn `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) của VIP: 400 burst ngẫu nhiên có BUSY và IDLE giữa các burst. Scoreboard thấy dữ liệu bị ghi lệch ở các burst dài, nên test khai báo `SCB_DATA_MISMATCH` là lỗi mong đợi. |

Base test: `ahb_memory_burst_base_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L58)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6))), `ahb_memory_vip_base_test` ([rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv](../rtl_demo/sim/ahb_memory_roalogic/tests/ahb_memory_tests.sv#L199)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### ahb_sram_roalogic

Top: `tb_ahb_sram` ([rtl_demo/sim/ahb_sram_roalogic/tb_ahb_sram.sv](../rtl_demo/sim/ahb_sram_roalogic/tb_ahb_sram.sv#L15)) — Master AHB của VIP nối với SRAM `ahb3lite_sram1rw` của Roa Logic; bộ nhớ được khởi tạo bằng 0 trong testbench.
Script: [rtl_demo/sim/ahb_sram_roalogic/run_ahb_sram.bat](../rtl_demo/sim/ahb_sram_roalogic/run_ahb_sram.bat) · loại trừ coverage: [rtl_demo/sim/ahb_sram_roalogic/cov_exclude.do](../rtl_demo/sim/ahb_sram_roalogic/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_sram_basic_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L9)) | 1 active master | Ghi bốn word rồi đọc lại. |
| `ahb_sram_burst_wrap_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L31)) (*) | 1 active master | Ghi một burst WRAP4 tại 0x14 và một burst WRAP8 tại 0x28, đều bắt đầu giữa khối quay vòng, rồi đọc lại từng word. Ở beat quay vòng, SRAM ghi đè lên ô của beat đầu và scoreboard báo `SCB_DATA_MISMATCH`. |
| `ahb_sram_pipelined_stress_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L62)) | 1 active master | Ghi rồi đọc lại liền nhau các burst INCR 16 word. |
| `ahb_sram_multi_size_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L86)) | 1 active master | Truy cập byte, halfword và word bằng `ahb_multi_size_seq` ([ahb/sv/seq_lib/ahb_multi_size_seq.sv](../ahb/sv/seq_lib/ahb_multi_size_seq.sv#L8)). |
| `ahb_sram_random_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L103)) | 1 active master | 20 cặp ghi rồi đọc lại ngẫu nhiên trong 1 KB đầu. |
| `ahb_sram_rand_xfer_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L148)) | 1 active master | 600 transfer ngẫu nhiên trong cửa sổ 512 byte, gồm SINGLE và INCR hai beat với mọi kích thước ở mọi địa chỉ hợp lệ, không có BUSY. Đây là phạm vi mà SRAM xử lý đúng. |
| `ahb_sram_incr_offset_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L177)) (*) | 1 active master | Ghi một burst INCR8 các word đè lên vùng đã có dữ liệu đã biết, rồi đọc lại từng word bằng transfer đơn. Từ beat thứ ba, dữ liệu của mỗi beat rơi vào ô của beat kế tiếp, và scoreboard thấy ô của beat 2 vẫn giữ giá trị cũ. |
| `ahb_sram_wrap_size_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L204)) (*) | 1 active master | Ghi rồi đọc lại các burst WRAP16 word, WRAP4 halfword và WRAP8 byte, mỗi burst bắt đầu giữa khối quay vòng, để kiểm tra địa chỉ quay vòng ở ba kích thước transfer. Beat cuối của mỗi burst ghi đè ô của beat đầu và scoreboard báo sai lệch. |
| `ahb_sram_busy_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L238)) (*) | 1 active master | Ghi các burst INCR hai beat có chu kỳ BUSY xen giữa hai beat (AHB cho phép), rồi đọc lại bằng transfer đơn. Beat SEQ đứng sau BUSY bị ghi vào địa chỉ của beat kế tiếp và scoreboard báo sai lệch. |
| `ahb_sram_vip_rand_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L283)) (*) | 1 active master | Chạy test dựng sẵn `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) của VIP: burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY. Với các burst dài và chu kỳ BUSY, scoreboard thấy dữ liệu bị ghi lệch sang ô kế tiếp, nên test khai báo `SCB_DATA_MISMATCH` là lỗi mong đợi. |
| `ahb_sram_vip_stress_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L284)) (*) | 1 active master | Chạy test dựng sẵn `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) của VIP: 400 burst ngẫu nhiên có BUSY và IDLE giữa các burst. Scoreboard thấy dữ liệu bị ghi lệch ở các burst dài, nên test khai báo `SCB_DATA_MISMATCH` là lỗi mong đợi. |

Base test: `ahb_sram_burst_base_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L123)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6))), `ahb_sram_vip_base_test` ([rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv](../rtl_demo/sim/ahb_sram_roalogic/tests/ahb_sram_tests.sv#L264)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### ahb_timer_roalogic

Top: `tb_ahb_timer` ([rtl_demo/sim/ahb_timer_roalogic/tb_ahb_timer.sv](../rtl_demo/sim/ahb_timer_roalogic/tb_ahb_timer.sv#L12)) — Master AHB của VIP nối với timer AHB3-Lite của Roa Logic.
Script: [rtl_demo/sim/ahb_timer_roalogic/run_ahb_timer.bat](../rtl_demo/sim/ahb_timer_roalogic/run_ahb_timer.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_timer_basic_test` ([rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv](../rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv#L7)) | 1 active master | Ghi và đọc lại hai thanh ghi PRESCALE (0x00) và IENABLE (0x0C) của timer. |
| `ahb_timer_compare_test` ([rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv](../rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv#L26)) | 1 active master | Cấu hình prescale 1, TIMECMP = 30 và bật ngắt, chờ 500 ns rồi đọc lại các thanh ghi để kiểm tra timer đã đếm. |
| `ahb_timer_irq_test` ([rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv](../rtl_demo/sim/ahb_timer_roalogic/tests/ahb_timer_tests.sv#L47)) | 1 active master | Ghi rồi đọc lại thanh ghi bật ngắt IENABLE. |

#### ahb_to_apb_roalogic

Top: `tb_ahb_to_apb_roalogic` ([rtl_demo/sim/ahb_to_apb_roalogic/tb_ahb_to_apb_roalogic.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tb_ahb_to_apb_roalogic.sv#L12)) — Master AHB của VIP nối với cầu nối AHB3-Lite → APB4 của Roa Logic, phía sau là GPIO APB.
Script: [rtl_demo/sim/ahb_to_apb_roalogic/run_ahb_to_apb_roalogic.bat](../rtl_demo/sim/ahb_to_apb_roalogic/run_ahb_to_apb_roalogic.bat) · loại trừ coverage: [rtl_demo/sim/ahb_to_apb_roalogic/cov_exclude.do](../rtl_demo/sim/ahb_to_apb_roalogic/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_to_apb_roalogic_basic_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L7)) | 1 active master | Ghi và đọc lại hai thanh ghi DIR (0x04) và OUT (0x08) của GPIO đi qua cầu nối AHB→APB. |
| `ahb_to_apb_roalogic_burst_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L26)) | 1 active master | Một chuỗi lần ghi liền nhau rồi một chuỗi lần đọc liền nhau qua cầu nối. |
| `ahb_to_apb_roalogic_stress_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L43)) | 1 active master | 10 cặp ghi và đọc xen kẽ trên thanh ghi OUT. |
| `ahb_to_apb_roalogic_burst_busy_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L86)) | 1 active master | Phát burst đủ mọi loại HBURST có chu kỳ BUSY giữa các beat qua cầu nối; các burst ghi chỉ nhắm vào các thanh ghi đọc/ghi của GPIO. |
| `ahb_to_apb_roalogic_subword_lane_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L119)) (*) | 1 active master | Ghi rồi đọc lại các transfer byte và halfword trên byte lane 1–3 qua cầu nối AHB→APB. Cầu nối dịch dữ liệu theo offset của địa chỉ trong khi PSTRB vẫn chọn đúng byte lane, nên giá trị đến GPIO và giá trị đọc về đều sai; scoreboard báo `SCB_DATA_MISMATCH`. |

Base test: `ahb_to_apb_roalogic_burst_base_test` ([rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv](../rtl_demo/sim/ahb_to_apb_roalogic/tests/ahb_to_apb_roalogic_tests.sv#L62)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### ahb_to_apb_shalan

Top: `tb_ahb_to_apb` ([rtl_demo/sim/ahb_to_apb_shalan/tb_ahb_to_apb.sv](../rtl_demo/sim/ahb_to_apb_shalan/tb_ahb_to_apb.sv#L17)) — Master AHB của VIP nối với cầu nối AHB_APB_BRIDGE của Mohamed Shalan, phía sau là `apb_gpio` của Roa Logic.
Script: [rtl_demo/sim/ahb_to_apb_shalan/run_ahb_to_apb.bat](../rtl_demo/sim/ahb_to_apb_shalan/run_ahb_to_apb.bat) · loại trừ coverage: [rtl_demo/sim/ahb_to_apb_shalan/cov_exclude.do](../rtl_demo/sim/ahb_to_apb_shalan/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `ahb_to_apb_basic_test` ([rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv](../rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv#L36)) | 1 active master | Ghi và đọc lại bốn thanh ghi GPIO qua cầu nối AHB→APB. |
| `ahb_to_apb_pipelined_test` ([rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv](../rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv#L56)) | 1 active master | Bốn lần ghi liền nhau trong pipeline, rồi bốn lần đọc liền nhau. |
| `ahb_to_apb_random_test` ([rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv](../rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv#L73)) | 1 active master | 10 cặp ghi rồi đọc lại ngẫu nhiên trên bốn thanh ghi. |

Base test: `ahb_to_apb_base_test` ([rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv](../rtl_demo/sim/ahb_to_apb_shalan/ahb_to_apb_tests.sv#L6)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### apb_gpio_roalogic

Top: `tb_apb_gpio` ([rtl_demo/sim/apb_gpio_roalogic/tb_apb_gpio.sv](../rtl_demo/sim/apb_gpio_roalogic/tb_apb_gpio.sv#L18)) — Master APB4 của VIP nối với `apb_gpio` của Roa Logic.
Script: [rtl_demo/sim/apb_gpio_roalogic/run_apb_gpio.bat](../rtl_demo/sim/apb_gpio_roalogic/run_apb_gpio.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_gpio_basic_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L36)) | 1 active master | Kiểm tra hướng, đầu ra và loopback của GPIO (trong testbench, gpio_i được nối với gpio_o). |
| `apb_gpio_sparse_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L59)) | 1 active master | Dùng PSTRB của APB4 để ghi từng byte một và kiểm tra các byte còn lại được giữ nguyên. |
| `apb_gpio_random_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L83)) | 1 active master | Ghi 25 giá trị ngẫu nhiên vào thanh ghi OUT và đọc lại từng giá trị. |
| `apb_gpio_registers_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L103)) | 1 active master | Ghi và so lại mọi thanh ghi cấu hình; so giá trị thanh ghi trạng thái trigger trước và sau khi xoá bằng ghi (bit trigger mức vẫn được đặt lại). |
| `apb_gpio_ral_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L138)) | 1 active master | Kiểm tra lớp thanh ghi: đọc giá trị reset bằng `uvm_reg_hw_reset_seq`, rồi sau mỗi lần ghi front-door một thanh ghi đọc/ghi, so mirror của tất cả các thanh ghi đó (phát hiện lần ghi lan sang thanh ghi khác). |

Base test: `apb_gpio_base_test` ([rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv](../rtl_demo/sim/apb_gpio_roalogic/tests/apb_gpio_tests.sv#L8)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_mux_roalogic

Top: `tb_apb_mux` ([rtl_demo/sim/apb_mux_roalogic/tb_apb_mux.sv](../rtl_demo/sim/apb_mux_roalogic/tb_apb_mux.sv#L9)) — Master APB4 của VIP nối với bộ mux `apb_mux` của Roa Logic, phía sau là hai slave GPIO.
Script: [rtl_demo/sim/apb_mux_roalogic/run_apb_mux.bat](../rtl_demo/sim/apb_mux_roalogic/run_apb_mux.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_mux_basic_test` ([rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv](../rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv#L20)) | 1 active master | Ghi và đọc lại qua bộ mux tới slave 0 (các thanh ghi DIR, OUT của GPIO). |
| `apb_mux_multi_slave_test` ([rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv](../rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv#L40)) | 1 active master | Kiểm tra định tuyến: truy cập slave 1, rồi quay lại slave 0. |
| `apb_mux_unmapped_test` ([rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv](../rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv#L66)) | 1 active master | Truy cập địa chỉ 0x2000, không thuộc slave nào của bộ mux. Test này không nằm trong `set TESTS=` của suite nên regression không chạy. |

Base test: `apb_mux_base_test` ([rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv](../rtl_demo/sim/apb_mux_roalogic/tests/apb_mux_tests.sv#L7)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_pwm_coppola

Top: `tb_apb_pwm` ([rtl_demo/sim/apb_pwm_coppola/tb_apb_pwm.sv](../rtl_demo/sim/apb_pwm_coppola/tb_apb_pwm.sv#L9)) — Master APB của VIP nối với bộ PWM của S. Coppola.
Script: [rtl_demo/sim/apb_pwm_coppola/run_apb_pwm.bat](../rtl_demo/sim/apb_pwm_coppola/run_apb_pwm.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_pwm_basic_test` ([rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv](../rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv#L20)) | 1 active master | Ghi và đọc lại mọi thanh ghi của bộ PWM. |
| `apb_pwm_duty_test` ([rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv](../rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv#L38)) | 1 active master | Đặt chu kỳ 20 và lần lượt duty cycle 25 %, 50 %, 75 %. |
| `apb_pwm_enable_test` ([rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv](../rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv#L60)) | 1 active master | Tắt PWM, rồi truy cập một thanh ghi không có trong bản đồ để đi qua nhánh default của thiết kế. |

Base test: `apb_pwm_base_test` ([rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv](../rtl_demo/sim/apb_pwm_coppola/tests/apb_pwm_tests.sv#L7)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_spi_qubit

Top: `tb_apb_spi` ([rtl_demo/sim/apb_spi_qubit/tb_apb_spi.sv](../rtl_demo/sim/apb_spi_qubit/tb_apb_spi.sv#L9)) — Master APB của VIP nối với lõi SPI APB của qubitroics.
Script: [rtl_demo/sim/apb_spi_qubit/run_apb_spi.bat](../rtl_demo/sim/apb_spi_qubit/run_apb_spi.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_spi_basic_test` ([rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv](../rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv#L31)) | 1 active master | Ghi và đọc lại thanh ghi điều khiển và thanh ghi baud rate. |
| `apb_spi_txrx_test` ([rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv](../rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv#L49)) | 1 active master | Ở chế độ master, dịch ra một byte, sau đó đọc lại trạng thái và dữ liệu. |
| `apb_spi_modes_test` ([rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv](../rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv#L75)) | 1 active master | Chạy hai transfer với các chế độ cực tính và pha clock khác nhau, và truy cập một địa chỉ mặc định. |

Base test: `apb_spi_base_test` ([rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv](../rtl_demo/sim/apb_spi_qubit/tests/apb_spi_tests.sv#L7)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_timer_efabless

Top: `tb_apb_timer_efabless` ([rtl_demo/sim/apb_timer_efabless/tb_apb_timer_efabless.sv](../rtl_demo/sim/apb_timer_efabless/tb_apb_timer_efabless.sv#L9)) — Master APB của VIP nối với timer EF_TCC32 của Efabless.
Script: [rtl_demo/sim/apb_timer_efabless/run_apb_timer_efabless.bat](../rtl_demo/sim/apb_timer_efabless/run_apb_timer_efabless.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_timer_efabless_basic_test` ([rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv](../rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv#L20)) | 1 active master | Ghi và đọc lại hai thanh ghi PERIOD và COUNTER_MATCH. |
| `apb_timer_efabless_compare_test` ([rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv](../rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv#L36)) | 1 active master | Đặt chu kỳ 30, match 15 và bật timer, rồi đọc giá trị timer và counter. |
| `apb_timer_efabless_irq_test` ([rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv](../rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv#L60)) | 1 active master | Kiểm tra phần ngắt: mặt nạ, trạng thái thô và trạng thái sau mặt nạ, xoá ngắt. |

Base test: `apb_timer_efabless_base_test` ([rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv](../rtl_demo/sim/apb_timer_efabless/tests/apb_timer_efabless_tests.sv#L7)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_uart_roalogic

Top: `tb_apb_uart_roalogic` ([rtl_demo/sim/apb_uart_roalogic/tb_apb_uart_roalogic.sv](../rtl_demo/sim/apb_uart_roalogic/tb_apb_uart_roalogic.sv#L9)) — Master APB4 của VIP nối với UART `apb_uart16550` của Roa Logic.
Script: [rtl_demo/sim/apb_uart_roalogic/run_apb_uart_roalogic.bat](../rtl_demo/sim/apb_uart_roalogic/run_apb_uart_roalogic.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `apb_uart_roalogic_basic_test` ([rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv](../rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv#L20)) | 1 active master | Ghi và đọc lại thanh ghi scratch của UART. |
| `apb_uart_roalogic_baud_test` ([rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv](../rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv#L36)) | 1 active master | Cấu hình divisor latch (DLAB) và thanh ghi điều khiển đường truyền. |
| `apb_uart_roalogic_loopback_test` ([rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv](../rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv#L60)) | 1 active master | Truyền hai byte ở chế độ loopback và đọc lại. |
| `apb_uart_roalogic_modem_test` ([rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv](../rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv#L106)) | 1 active master | Kiểm tra điều khiển và trạng thái modem cùng thanh ghi nhận dạng ngắt. |

Base test: `apb_uart_roalogic_base_test` ([rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv](../rtl_demo/sim/apb_uart_roalogic/tests/apb_uart_roalogic_tests.sv#L7)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### axi_crossbar_forencich

Top: `tb_axi_crossbar` ([rtl_demo/sim/axi_crossbar_forencich/tb_axi_crossbar.sv](../rtl_demo/sim/axi_crossbar_forencich/tb_axi_crossbar.sv#L12)) — Hai master AXI của VIP nối vào crossbar 2×2 của Alex Forencich, hai cổng ra là hai slave AXI của VIP làm bộ nhớ.
Script: [rtl_demo/sim/axi_crossbar_forencich/run_axi_crossbar.bat](../rtl_demo/sim/axi_crossbar_forencich/run_axi_crossbar.bat) · loại trừ coverage: [rtl_demo/sim/axi_crossbar_forencich/cov_exclude.do](../rtl_demo/sim/axi_crossbar_forencich/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_crossbar_basic_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L43)) | 2 active master / 2 active slave | Mỗi master ghi rồi đọc lại RAM của mình: master 0 tới RAM 0 (0x0000_1000), master 1 tới RAM 1 (0x8000_2000). |
| `axi_crossbar_cross_traffic_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L60)) | 2 active master / 2 active slave | Định tuyến chéo: master 0 truy cập RAM 1 (0x8000_1000), master 1 truy cập RAM 0 (0x0000_2000). |
| `axi_crossbar_concurrent_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L77)) | 2 active master / 2 active slave | Hai master chạy đồng thời và luân phiên truy cập cả hai RAM. |
| `axi_crossbar_decerr_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L100)) | 2 active master / 2 active slave | Cả hai master truy cập địa chỉ ngoài hai vùng RAM bằng lệnh ghi một word, đọc đơn và đọc burst; crossbar phải trả DECERR. |
| `axi_crossbar_decerr_burst_write_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L139)) (*) | 2 active master / 2 active slave | Ghi một burst 4 beat tới địa chỉ không thuộc vùng nào của crossbar, nơi crossbar phải tự trả DECERR. Crossbar trả phản hồi B ngay khi giải mã địa chỉ, trước khi nhận beat WLAST, và checker báo `B_BEFORE_WLAST` (A3.3.1). |
| `axi_crossbar_decerr_lockup_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L171)) (*) | 2 active master / 2 active slave | Đọc một beat tới địa chỉ không thuộc vùng nào, rồi cùng master đó đọc lại một địa chỉ hợp lệ. Sau giao dịch DECERR, cổng của crossbar không nhận thêm địa chỉ nào và checker báo `AR_TIMEOUT`. |
| `axi_crossbar_burst_stress_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L205)) | 2 active master / 2 active slave | Hai master cùng chạy burst ngẫu nhiên có ràng buộc (mọi loại burst và kích thước, 16 ID, nhiều giao dịch đang chờ), mỗi master ở các vùng riêng trên cả hai RAM. |
| `axi_crossbar_vip_rand_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L292)) | 2 active master / 2 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên hai master, trong hai cửa sổ 4 KB thuộc hai RAM. |
| `axi_crossbar_vip_stress_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L293)) | 2 active master / 2 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên hai master. Slave VIP không xen kẽ dữ liệu đọc ở testbench này (`rand_interleave = 0`), vì crossbar xử lý sai trường hợp đó. |
| `axi_crossbar_interleave_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L255)) (*) | 2 active master / 2 active slave | Hai master cùng đọc cả hai RAM với nhiều ID, trong khi các slave VIP trả dữ liệu đọc của những ID khác nhau xen kẽ nhau, điều AXI4 cho phép. Checker phía master thấy RID không khớp lệnh đọc nào đang chờ, scoreboard thấy dữ liệu sai, sau đó crossbar ngừng nhận địa chỉ đọc (`AR_TIMEOUT`, `R_TIMEOUT`). |

Base test: `axi_crossbar_base_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L8)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6))), `axi_crossbar_vip_base_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L242)) (kế thừa `axi_crossbar_base_test` ([rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv](../rtl_demo/sim/axi_crossbar_forencich/tests/axi_crossbar_tests.sv#L8)))

#### axi_fifo_forencich

Top: `tb_axi_fifo` ([rtl_demo/sim/axi_fifo_forencich/tb_axi_fifo.sv](../rtl_demo/sim/axi_fifo_forencich/tb_axi_fifo.sv#L12)) — Master AXI của VIP nối với FIFO AXI4 của Alex Forencich, phía sau là `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)).
Script: [rtl_demo/sim/axi_fifo_forencich/run_axi_fifo.bat](../rtl_demo/sim/axi_fifo_forencich/run_axi_fifo.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_fifo_basic_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L6)) | 1 active master | Ghi rồi đọc lại vài word qua FIFO bằng helper của base test. |
| `axi_fifo_burst_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L21)) | 1 active master | Ghi rồi đọc lại một burst INCR4 với ID 2, có tự kiểm tra. |
| `axi_fifo_stress_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L40)) | 1 active master | 8 cặp ghi và đọc xen kẽ. |
| `axi_fifo_burst_stress_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L59)) | 1 active master | Chạy `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP qua FIFO, chỉ dùng burst FIXED và INCR vì RAM phía sau (`axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4))) không hỗ trợ WRAP. |
| `axi_fifo_full_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L69)) | 1 active master | Làm đầy FIFO dữ liệu ghi 8 mục: 100 burst dài trong khi BREADY bị giữ thấp 90% số chu kỳ, để RAM giữ lại dữ liệu ghi của burst kế tiếp. |
| `axi_fifo_vip_rand_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L94)) | 1 active master | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP qua FIFO, không dùng burst WRAP vì RAM phía sau không hỗ trợ. |

Base test: `axi_fifo_vip_base_test` ([rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv](../rtl_demo/sim/axi_fifo_forencich/tests/axi_fifo_tests.sv#L82)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

#### axi_ram_forencich

Top: `tb_axi_ram` ([rtl_demo/sim/axi_ram_forencich/tb_axi_ram.sv](../rtl_demo/sim/axi_ram_forencich/tb_axi_ram.sv#L12)) — Master AXI của VIP nối với RAM AXI4 của Alex Forencich.
Script: [rtl_demo/sim/axi_ram_forencich/run_axi_ram.bat](../rtl_demo/sim/axi_ram_forencich/run_axi_ram.bat) · loại trừ coverage: [rtl_demo/sim/axi_ram_forencich/cov_exclude.do](../rtl_demo/sim/axi_ram_forencich/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_ram_basic_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L128)) | 1 active master | Bốn lần ghi một word với ID 0–3, sau đó đọc lại cả bốn (`axi_ram_basic_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L9))). |
| `axi_ram_burst_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L138)) | 1 active master | Ghi rồi đọc lại các burst INCR4, INCR16 và WRAP4 (`axi_ram_burst_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L27))). |
| `axi_ram_wstrb_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L148)) | 1 active master | Kiểm tra byte enable: ghi 0x11223344, rồi chỉ ghi byte 0 và byte 2, đọc lại phải được 0x11CC33AA (`axi_ram_wstrb_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L51))). |
| `axi_ram_pipelined_stress_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L158)) | 1 active master | Bốn burst ghi 8 beat liền nhau, rồi bốn burst đọc tương ứng (`axi_ram_pipelined_stress_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L69))). |
| `axi_ram_random_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L168)) | 1 active master | 20 burst INCR ngẫu nhiên dài 1–4 word với ID và địa chỉ ngẫu nhiên, mỗi burst ghi rồi đọc lại (`axi_ram_random_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L88))). |
| `axi_ram_stress_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L182)) | 1 active master | Chạy `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP với 1000 giao dịch, chỉ dùng burst FIXED và INCR vì RAM đánh địa chỉ burst WRAP như INCR. |
| `axi_ram_wrap_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L194)) (*) | 1 active master | Ghi một burst WRAP4 bắt đầu giữa khối 16 byte, rồi đọc lại cả khối bằng một burst INCR. Theo A3.4.1, burst WRAP phải quay về đầu khối; RAM lại tăng địa chỉ như INCR nên ghi ra ngoài khối, và scoreboard báo `SCB_FAIL` ở các word lẽ ra phải được ghi. |
| `axi_ram_vip_rand_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L234)) | 1 active master | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP, không dùng burst WRAP vì RAM không hỗ trợ. |

Base test: `axi_ram_vip_base_test` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L219)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

| Sequence riêng của suite | Mô tả |
|:---|:---|
| `axi_ram_basic_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L9)) | Bốn lần ghi một word với ID 0–3, sau đó đọc lại cả bốn. |
| `axi_ram_burst_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L27)) | Ghi rồi đọc lại lần lượt các burst INCR4, INCR16 và WRAP4. |
| `axi_ram_wstrb_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L51)) | Ghi 0x11223344, rồi chỉ ghi byte 0 và byte 2 bằng WSTRB, kết quả đọc lại phải là 0x11CC33AA. |
| `axi_ram_pipelined_stress_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L69)) | Bốn burst ghi 8 beat liền nhau, rồi bốn burst đọc. |
| `axi_ram_random_seq` ([rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv](../rtl_demo/sim/axi_ram_forencich/tests/axi_ram_tests.sv#L88)) | 20 burst INCR ngẫu nhiên dài 1–4 word với ID và địa chỉ ngẫu nhiên, mỗi burst ghi rồi đọc lại. |

#### axi_register_forencich

Top: `tb_axi_register` ([rtl_demo/sim/axi_register_forencich/tb_axi_register.sv](../rtl_demo/sim/axi_register_forencich/tb_axi_register.sv#L12)) — Master AXI của VIP nối với register slice AXI4 của Alex Forencich, phía sau là `axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4)).
Script: [rtl_demo/sim/axi_register_forencich/run_axi_register.bat](../rtl_demo/sim/axi_register_forencich/run_axi_register.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_register_basic_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L6)) | 1 active master | Ghi rồi đọc lại vài word qua register slice bằng helper của base test. |
| `axi_register_burst_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L21)) | 1 active master | Ghi rồi đọc lại một burst INCR4 với ID 1, có tự kiểm tra. |
| `axi_register_stress_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L40)) | 1 active master | 8 cặp ghi và đọc xen kẽ. |
| `axi_register_burst_stress_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L59)) | 1 active master | Chạy `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP qua register slice, chỉ dùng burst FIXED và INCR vì RAM phía sau (`axi_ram` ([axi/tb/axi_ram.sv](../axi/tb/axi_ram.sv#L4))) không hỗ trợ WRAP. |
| `axi_register_vip_rand_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L78)) | 1 active master | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP qua register slice, không dùng burst WRAP vì RAM phía sau không hỗ trợ. |

Base test: `axi_register_vip_base_test` ([rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv](../rtl_demo/sim/axi_register_forencich/tests/axi_register_tests.sv#L67)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

#### axi_to_ahb_kasugano

Top: `tb_axi_to_ahb` ([rtl_demo/sim/axi_to_ahb_kasugano/tb_axi_to_ahb.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tb_axi_to_ahb.sv#L12)) — Master AXI của VIP nối với cầu nối AXI→AHB của KasuganoSoraaa, phía sau là slave AHB của VIP làm bộ nhớ.
Script: [rtl_demo/sim/axi_to_ahb_kasugano/run_axi_to_ahb.bat](../rtl_demo/sim/axi_to_ahb_kasugano/run_axi_to_ahb.bat) · loại trừ coverage: [rtl_demo/sim/axi_to_ahb_kasugano/cov_exclude.do](../rtl_demo/sim/axi_to_ahb_kasugano/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_to_ahb_basic_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L100)) | 1 active master / 1 active slave | Ghi rồi đọc lại hai word (0x1000 và 0x1008) qua cầu nối AXI→AHB. |
| `axi_to_ahb_stress_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L130)) | 1 active master / 1 active slave | Bốn lần ghi rồi đọc lại liên tiếp ở các địa chỉ 0x1000–0x1018. |
| `axi_to_ahb_random_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L157)) | 1 active master / 1 active slave | 10 lần ghi giá trị ngẫu nhiên rồi đọc lại, mỗi lần cách nhau 8 byte. |
| `axi_to_ahb_burst_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L197)) | 1 active master / 1 active slave | Ghi rồi đọc lại một burst INCR4 qua cầu nối (`axi_to_ahb_burst_seq` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L184))). |
| `axi_to_ahb_seq_burst_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L246)) | 1 active master / 1 active slave | 300 burst chạy lần lượt từng cái một, mỗi burst ghi rồi đọc lại; scoreboard AXI kiểm tra từng byte. |
| `axi_to_ahb_outstanding_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L281)) | 1 active master / 1 active slave | Nhiều giao dịch đang chờ cùng lúc: bốn lệnh ghi một beat đồng thời với bốn ID, rồi bốn burst đọc INCR và bốn burst đọc INCR/WRAP đồng thời. |
| `axi_to_ahb_wait_state_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L461)) | 1 active master / 1 active slave | Slave AHB chèn 0–3 chu kỳ chờ mỗi transfer, trong khi chạy lần lượt 300 transfer đơn và burst INCR/WRAP hai beat, độ rộng 8–64 bit, ghi rồi đọc lại. |
| `axi_to_ahb_w_before_aw_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L319)) (*) | 1 active master / 1 active slave | Ghi một word trong đó master đưa WVALID lên trước AWVALID ba chu kỳ, điều A3.3.1 cho phép. Cầu nối không giữ dữ liệu ghi đến trước, nên lệnh ghi bị mất và không có phản hồi B (`B_RESP_TIMEOUT`). |
| `axi_to_ahb_wr_rd_overlap_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L347)) (*) | 1 active master / 1 active slave | Phát một lệnh đọc trong lúc một lệnh ghi đang diễn ra, với ID và địa chỉ khác nhau. Cầu nối phục vụ lệnh ghi nhưng lệnh đọc không bao giờ nhận được phản hồi (`R_RESP_TIMEOUT`). |
| `axi_to_ahb_unaligned_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L378)) (*) | 1 active master / 1 active slave | Ghi một word ở địa chỉ không căn theo word, điều A3.4.1 cho phép (các byte nằm dưới địa chỉ không được ghi). Cầu nối chuyển nguyên địa chỉ này sang HADDR, và checker AHB báo vi phạm quy tắc căn địa chỉ (`ALIGNMENT`). |
| `axi_to_ahb_fixed_burst_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L402)) (*) | 1 active master / 1 active slave | Ghi một burst FIXED 4 beat, rồi đọc lại địa chỉ đó bằng burst INCR. Theo AXI, ô nhớ phải giữ beat ghi cuối cùng; scoreboard thấy giá trị khác (`SCB_FAIL`) và checker thấy RLAST ở sai vị trí. |
| `axi_to_ahb_concurrent_wr_burst_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L430)) (*) | 1 active master / 1 active slave | Phát hai burst ghi cùng lúc với ID 1 và ID 2 (hai beat và một beat), để có hai giao dịch ghi cùng đang chờ. Cầu nối chỉ trả một phản hồi B, phản hồi còn lại bị mất (`B_RESP_TIMEOUT`). |
| `axi_to_ahb_burst_wait_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L495)) (*) | 1 active master / 1 active slave | Đọc một burst INCR 4 beat trong khi slave AHB chèn chu kỳ chờ giữa các beat. Cầu nối không đánh dấu RLAST ở beat cuối nên lệnh đọc không bao giờ kết thúc; checker báo `RLAST_NOT_EARLY` và `R_RESP_TIMEOUT`. |
| `axi_to_ahb_wvalid_gap_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L526)) (*) | 1 active master / 1 active slave | Ghi một burst trong đó master hạ WVALID giữa các beat, điều A3.2.1 cho phép. Cầu nối không xử lý được khoảng trống này nên lệnh ghi không có phản hồi B (`B_RESP_TIMEOUT`). |

Base test: `axi2ahb_base_test` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L64)) (kế thừa `uvm_test`)

| Sequence riêng của suite | Mô tả |
|:---|:---|
| `axi_to_ahb_burst_seq` ([rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv](../rtl_demo/sim/axi_to_ahb_kasugano/tests/axi_to_ahb_tests.sv#L184)) | Ghi rồi đọc lại một burst INCR4 với ID 1 qua cầu nối, có tự kiểm tra. |

#### axi_to_apb_zipcpu

Top: `tb_axi_to_apb` ([rtl_demo/sim/axi_to_apb_zipcpu/tb_axi_to_apb.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tb_axi_to_apb.sv#L15)) — Master AXI của VIP nối với cầu nối axil2apb của ZipCPU, phía sau là `apb_gpio`.
Script: [rtl_demo/sim/axi_to_apb_zipcpu/run_axi_to_apb.bat](../rtl_demo/sim/axi_to_apb_zipcpu/run_axi_to_apb.bat) · loại trừ coverage: [rtl_demo/sim/axi_to_apb_zipcpu/cov_exclude.do](../rtl_demo/sim/axi_to_apb_zipcpu/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_to_apb_basic_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L27)) | 1 active master | Ghi và đọc lại bốn thanh ghi GPIO qua cầu nối AXI4-Lite → APB. |
| `axi_to_apb_stress_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L48)) | 1 active master | Các cặp ghi rồi đọc liên tiếp với các mẫu dữ liệu xen kẽ. |
| `axi_to_apb_random_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L69)) | 1 active master | 10 cặp ghi rồi đọc ngẫu nhiên trên bốn thanh ghi. |
| `axi_to_apb_pipelined_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L95)) | 1 active master | Bốn luồng chạy cùng lúc, mỗi luồng ghi rồi đọc một thanh ghi riêng, để kênh ghi và kênh đọc tranh chấp phía APB và yêu cầu mới đến khi cầu nối đang bận. |
| `axi_to_apb_first_rw_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L135)) (*) | 1 active master | Ngay sau reset, phát lệnh ghi đầu tiên và lệnh đọc đầu tiên cùng một chu kỳ. Thanh ghi luân phiên đọc/ghi của cầu nối không có giá trị reset (X trong mô phỏng), nên lệnh đọc đi ra APB còn lệnh ghi bị mất, không có phản hồi B (`B_RESP_TIMEOUT`). |

Base test: `axi_to_apb_base_test` ([rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv](../rtl_demo/sim/axi_to_apb_zipcpu/tests/axi_to_apb_tests.sv#L8)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

#### axi_to_axil_forencich

Top: `tb_axi_to_axil` ([rtl_demo/sim/axi_to_axil_forencich/tb_axi_to_axil.sv](../rtl_demo/sim/axi_to_axil_forencich/tb_axi_to_axil.sv#L12)) — Master AXI của VIP nối với bộ chuyển AXI4 → AXI4-Lite của Alex Forencich, phía sau là `axil_ram`.
Script: [rtl_demo/sim/axi_to_axil_forencich/run_axi_to_axil.bat](../rtl_demo/sim/axi_to_axil_forencich/run_axi_to_axil.bat) · loại trừ coverage: [rtl_demo/sim/axi_to_axil_forencich/cov_exclude.do](../rtl_demo/sim/axi_to_axil_forencich/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axi_to_axil_basic_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L6)) | 1 active master | Ghi rồi đọc lại vài word qua bộ chuyển AXI4 → AXI4-Lite bằng helper của base test. |
| `axi_to_axil_burst_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L21)) | 1 active master | Ghi rồi đọc lại một burst INCR4 với ID 3, có tự kiểm tra. |
| `axi_to_axil_stress_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L40)) | 1 active master | 8 cặp ghi và đọc xen kẽ. |
| `axi_to_axil_burst_stress_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L59)) | 1 active master | Chạy `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP qua bộ chuyển, chỉ dùng burst INCR vì bộ chuyển không xét AxBURST mà tách mọi burst thành các transfer AXI4-Lite tăng dần. |
| `axi_to_axil_vip_rand_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L80)) | 1 active master | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP, chỉ dùng burst INCR vì bộ chuyển coi mọi burst là INCR. |

Base test: `axi_to_axil_vip_base_test` ([rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv](../rtl_demo/sim/axi_to_axil_forencich/tests/axi_to_axil_tests.sv#L68)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

#### axil_ram_forencich

Top: `tb_axil_ram` ([rtl_demo/sim/axil_ram_forencich/tb_axil_ram.sv](../rtl_demo/sim/axil_ram_forencich/tb_axil_ram.sv#L8)) — Master AXI của VIP nối với RAM AXI4-Lite `axil_ram` của Alex Forencich.
Script: [rtl_demo/sim/axil_ram_forencich/run_axil_ram.bat](../rtl_demo/sim/axil_ram_forencich/run_axil_ram.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `axil_ram_basic_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L6)) | 1 active master | Ghi rồi đọc lại một word bằng helper của base test. |
| `axil_ram_random_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L21)) | 1 active master | Ghi 8 word ngẫu nhiên, rồi đọc lại và so sánh. |
| `axil_ram_strobe_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L40)) | 1 active master | Kiểm tra WSTRB: ghi byte 0 rồi byte 1 lên một word đã xoá, đọc lại phải được 0x0000BBAA. |
| `axil_ram_vip_rand_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L77)) | 1 active master | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP ở chế độ AXI4-Lite (một beat, không ID). |
| `axil_ram_vip_stress_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L78)) | 1 active master | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP ở chế độ AXI4-Lite, với back-pressure ở master. |

Base test: `axil_ram_vip_base_test` ([rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv](../rtl_demo/sim/axil_ram_forencich/tests/axil_ram_tests.sv#L58)) (kế thừa `axi_base_test` ([axi/tests/axi_base_test.sv](../axi/tests/axi_base_test.sv#L6)))

## IP của Lattice Radiant (`lattice_ip/`)

#### ahb_2_apb

Top: `tb_top` ([lattice_ip/ahb_2_apb/sim/tb_top.sv](../lattice_ip/ahb_2_apb/sim/tb_top.sv#L16)) — Master AHB của VIP nối với cầu nối ahb_2_apb của Lattice Radiant, phía sau là slave APB của VIP làm bộ nhớ.
Script: [lattice_ip/ahb_2_apb/sim/run_questa.bat](../lattice_ip/ahb_2_apb/sim/run_questa.bat) · loại trừ coverage: [lattice_ip/ahb_2_apb/sim/cov_exclude.do](../lattice_ip/ahb_2_apb/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `lattice_ahb2apb_basic_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L36)) | 1 active master, 1 passive master / 1 active slave | Ghi và đọc lại ba word qua cầu nối AHB→APB. |
| `lattice_ahb2apb_pipelined_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L54)) | 1 active master, 1 passive master / 1 active slave | 8 lần ghi liên tiếp trong pipeline, rồi 8 lần đọc. |
| `lattice_ahb2apb_random_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L71)) | 1 active master, 1 passive master / 1 active slave | 20 cặp ghi rồi đọc lại ngẫu nhiên trong 256 byte đầu. |
| `lattice_ahb2apb_stress_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L99)) | 1 active master, 1 passive master / 1 active slave | Chạy test dựng sẵn `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) của VIP trên testbench này: 400 burst ngẫu nhiên có BUSY và IDLE giữa các burst, trong khi các slave chủ động của VIP chèn 0–3 chu kỳ chờ. |
| `lattice_ahb2apb_error_resp_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L100)) | 1 active master, 1 passive master / 1 active slave | Chạy test dựng sẵn `ahb_error_resp_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L182)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả ERROR hai chu kỳ cho khoảng 20% số transfer. |
| `lattice_ahb2apb_addr_sweep_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L101)) | 1 active master, 1 passive master / 1 active slave | Chạy test dựng sẵn `ahb_addr_sweep_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L128)) của VIP trên testbench này: ghi từng word trong 256 byte đầu cửa sổ rồi đọc lại và tự so sánh. |
| `lattice_ahb2apb_subword_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L102)) (*) | 1 active master, 1 passive master / 1 active slave | Ghi một word, rồi ghi một byte bên trong word đó, sau đó đọc lại cả word. Cầu nối được sinh với cổng APB3 không có PSTRB, nên lệnh ghi byte ghi cả word và các byte còn lại bị đè; scoreboard báo `SCB_DATA_MISMATCH`. |

Base test: `lattice_ahb2apb_base_test` ([lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv](../lattice_ip/ahb_2_apb/sim/lattice_ahb2apb_tests.sv#L6)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### ahb_feedthrough

Top: `tb_top` ([lattice_ip/ahb_feedthrough/sim/tb_top.sv](../lattice_ip/ahb_feedthrough/sim/tb_top.sv#L15)) — Master AHB của VIP nối qua khối ahb_feedthrough của Lattice Radiant (tín hiệu đi thẳng) tới slave AHB của VIP.
Script: [lattice_ip/ahb_feedthrough/sim/run_questa.bat](../lattice_ip/ahb_feedthrough/sim/run_questa.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `lattice_ahb_feed_basic_test` ([lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv](../lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv#L14)) | 1 active master / 1 active slave | Ghi và đọc lại hai word qua khối feedthrough. |
| `lattice_ahb_feed_sequential_test` ([lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv](../lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv#L33)) | 1 active master / 1 active slave | 16 lần ghi liên tiếp trong pipeline, rồi 16 lần đọc. |
| `lattice_ahb_feed_random_test` ([lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv](../lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv#L50)) | 1 active master / 1 active slave | 20 cặp ghi rồi đọc lại ngẫu nhiên trong 256 byte đầu. |
| `ahb_addr_sweep_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L128)) | 1 active master / 1 active slave | Quét 256 byte đầu của cửa sổ: ghi từng word rồi đọc lại và tự so sánh. |
| `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) | 1 active master / 1 active slave | Chạy burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY, đồng thời trên mọi master chủ động; mỗi master dùng một phần riêng của cửa sổ bộ nhớ. |

Base test: `lattice_ahb_feed_base_test` ([lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv](../lattice_ip/ahb_feedthrough/sim/lattice_ahb_feed_tests.sv#L6)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### ahb_inter

Top: `tb_top` ([lattice_ip/ahb_inter/sim/tb_top.sv](../lattice_ip/ahb_inter/sim/tb_top.sv#L14)) — Interconnect AHB 2×2 của Lattice Radiant: hai master AHB của VIP ở cổng S00 và S01, hai slave AHB của VIP làm bộ nhớ ở cổng M00 và M01.
Script: [lattice_ip/ahb_inter/sim/run_questa.bat](../lattice_ip/ahb_inter/sim/run_questa.bat) · loại trừ coverage: [lattice_ip/ahb_inter/sim/cov_exclude.do](../lattice_ip/ahb_inter/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `lattice_ahb_inter_m00_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L26)) | 2 active master / 2 active slave | Tám lần ghi rồi tám lần đọc vào bộ nhớ ở cổng ra M00 (vùng 0x0000). |
| `lattice_ahb_inter_m01_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L41)) | 2 active master / 2 active slave | Tám lần ghi rồi tám lần đọc vào bộ nhớ ở cổng ra M01 (vùng 0x2000). |
| `lattice_ahb_inter_crossbank_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L57)) | 2 active master / 2 active slave | 20 cặp ghi rồi đọc lại ngẫu nhiên, được định tuyến lúc tới M00, lúc tới M01. |
| `lattice_ahb_inter_stress_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L85)) | 2 active master / 2 active slave | Chạy test dựng sẵn `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) của VIP trên testbench này: 400 burst ngẫu nhiên có BUSY và IDLE giữa các burst, trong khi các slave chủ động của VIP chèn 0–3 chu kỳ chờ. |
| `lattice_ahb_inter_error_resp_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L86)) | 2 active master / 2 active slave | Chạy test dựng sẵn `ahb_error_resp_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L182)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả ERROR hai chu kỳ cho khoảng 20% số transfer. |
| `lattice_ahb_inter_rand_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L87)) | 2 active master / 2 active slave | Chạy test dựng sẵn `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) của VIP trên testbench này: burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY, chạy đồng thời trên mọi master, mỗi master trong một phần riêng của cửa sổ bộ nhớ. |
| `lattice_ahb_inter_unmapped_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L85)) | 2 active master / 2 active slave | Tình huống biên: cả hai master truy cập ngoài hai cửa sổ bộ nhớ, trước bằng một word rồi bằng một burst INCR4 mà master huỷ khi nhận ERROR; slave mặc định của interconnect phải trả ERROR hai chu kỳ. |

Base test: `lattice_ahb_inter_base_test` ([lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv](../lattice_ip/ahb_inter/sim/lattice_ahb_inter_tests.sv#L6)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### apb_feed

Top: `tb_top` ([lattice_ip/apb_feed/sim/tb_top.sv](../lattice_ip/apb_feed/sim/tb_top.sv#L19)) — Master APB của VIP nối qua khối apb_feed của Lattice Radiant (địa chỉ 10 bit) tới slave APB của VIP.
Script: [lattice_ip/apb_feed/sim/run_questa.bat](../lattice_ip/apb_feed/sim/run_questa.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `lattice_apb_feed_basic_test` ([lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv](../lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv#L18)) | 1 active master / 1 active slave | Ghi và đọc lại qua khối feedthrough, có tự kiểm tra. |
| `lattice_apb_feed_burst_test` ([lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv](../lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv#L41)) | 1 active master / 1 active slave | 16 lần ghi rồi 16 lần đọc (chính là `apb_burst_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L105)) chung, giữ dưới tên của suite). |
| `lattice_apb_feed_random_test` ([lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv](../lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv#L64)) | 1 active master / 1 active slave | 50 transfer ngẫu nhiên trong dải địa chỉ 10 bit của khối. |
| `apb_addr_sweep_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L166)) | 1 active master / 1 active slave | Quét 256 byte đầu của cửa sổ địa chỉ: ghi từng word rồi đọc lại và tự so sánh. |
| `apb_back2back_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L144)) | 1 active master / 1 active slave | Phát các transfer nối tiếp nhau không có chu kỳ nghỉ để kiểm tra slave theo kịp nhịp SETUP ngay sau ACCESS. |

Base test: `lattice_apb_feed_base_test` ([lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv](../lattice_ip/apb_feed/sim/lattice_apb_feed_tests.sv#L6)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

#### apb_inter

Top: `tb_top` ([lattice_ip/apb_inter/sim/tb_top.sv](../lattice_ip/apb_inter/sim/tb_top.sv#L18)) — Interconnect APB 2×2 của Lattice Radiant: hai master APB của VIP ở cổng S00 và S01, hai slave APB của VIP làm bộ nhớ ở M00 (bank 0) và M01 (bank 1).
Script: [lattice_ip/apb_inter/sim/run_questa.bat](../lattice_ip/apb_inter/sim/run_questa.bat) · loại trừ coverage: [lattice_ip/apb_inter/sim/cov_exclude.do](../lattice_ip/apb_inter/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `lattice_apb_inter_m00_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L66)) | 2 active master / 2 active slave | Tám lần ghi rồi đọc lại và tự so sánh vào bank 0 ở cổng ra M00 (0x000–0x3FF). |
| `lattice_apb_inter_m01_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L80)) | 2 active master / 2 active slave | Tám lần ghi rồi đọc lại và tự so sánh vào bank 1 ở cổng ra M01 (0x400–0x7FF). |
| `lattice_apb_inter_crossbank_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L94)) | 2 active master / 2 active slave | Ghi một chuỗi vào bank 0 rồi bank 1, sau đó đọc lại lần lượt cả hai bank. |
| `lattice_apb_inter_random_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L111)) | 2 active master / 2 active slave | Transfer ngẫu nhiên lần lượt trong bank 0 và bank 1. |
| `lattice_apb_inter_stress_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L135)) | 2 active master / 2 active slave | Chạy test dựng sẵn `apb_stress_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L213)) của VIP trên testbench này: giao dịch ngẫu nhiên trên mọi master cộng một chuỗi back-to-back, trong khi các slave chủ động của VIP chèn chu kỳ chờ. |
| `lattice_apb_inter_error_resp_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L136)) | 2 active master / 2 active slave | Chạy test dựng sẵn `apb_error_resp_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L243)) của VIP trên testbench này: giao dịch ngẫu nhiên trong khi các slave chủ động của VIP trả PSLVERR cho khoảng 20% số transfer. |
| `lattice_apb_inter_back2back_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L137)) | 2 active master / 2 active slave | Chạy test dựng sẵn `apb_back2back_test` ([apb/tests/apb_generic_tests.sv](../apb/tests/apb_generic_tests.sv#L144)) của VIP trên testbench này: các transfer nối tiếp nhau không có chu kỳ nghỉ. |
| `lattice_apb_inter_unmapped_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L135)) | 2 active master / 2 active slave | Tình huống biên: cả hai master truy cập ngoài hai bộ nhớ, slave mặc định của interconnect phải trả PSLVERR, sau đó các truy cập bình thường vẫn phải đúng. |

Base test: `lattice_apb_inter_base_test` ([lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv](../lattice_ip/apb_inter/sim/lattice_apb_inter_tests.sv#L6)) (kế thừa `apb_base_test` ([apb/tests/apb_base_test.sv](../apb/tests/apb_base_test.sv#L6)))

## IP của Xilinx Vivado (`vivado_ip/`)

Dùng chung cho các IP AXI một đường: testbench [vivado_ip/common/tb_axi_path.sv](../vivado_ip/common/tb_axi_path.sv) và bộ test [vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv):

| Class | Mô tả |
|:---|:---|
| `vivado_axi_base_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L7)) | Base test chung cho các IP AXI của Vivado: đọc cấu hình của testbench (số slave, cửa sổ địa chỉ, có ID hay không, độ rộng hai phía) và đặt các knob cho test dựng sẵn. |
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |
| `vivado_axi_regression_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L129)) | Chạy test dựng sẵn `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) của VIP trên testbench này: toàn bộ thư viện sequence của AXI VIP qua `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)). |

#### ahblite_axi_bridge_0

Top: `tb_top` ([vivado_ip/ahblite_axi_bridge_0/sim/tb_top.sv](../vivado_ip/ahblite_axi_bridge_0/sim/tb_top.sv#L9)) — Master AHB của VIP nối với cầu nối AHB-Lite → AXI4 của Vivado, phía sau là slave AXI của VIP làm bộ nhớ.
Script: [vivado_ip/ahblite_axi_bridge_0/sim/run_questa.bat](../vivado_ip/ahblite_axi_bridge_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/ahblite_axi_bridge_0/sim/cov_exclude.do](../vivado_ip/ahblite_axi_bridge_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_ahb2axi_smoke_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L49)) | 1 active master / 1 active slave | Ghi và đọc lại một word qua cầu nối AHB-Lite → AXI. |
| `vivado_ahb2axi_rw_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L60)) | 1 active master / 1 active slave | 40 lần ghi byte, halfword hoặc word ngẫu nhiên, mỗi lần đọc lại ngay. |
| `vivado_ahb2axi_burst_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L76)) | 1 active master / 1 active slave | Ghi các burst INCR4/8/16, WRAP4/8/16 và INCR không định độ dài có BUSY, rồi đọc lại bằng burst và so từng beat. |
| `vivado_ahb2axi_err_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L103)) | 1 active master / 1 active slave | Slave AXI trả SLVERR, cầu nối phải chuyển thành ERROR trên AHB. |
| `vivado_ahb2axi_narrow_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L123)) (*) | 1 active master / 1 active slave | Ghi một word, rồi ghi một byte bên trong word đó ở offset 1–3, sau đó đọc lại. IP được sinh không hỗ trợ transfer hẹp nên cầu nối phát WSTRB = 1111 cho lệnh ghi byte: checker AXI báo `WSTRB_ACTIVE_LANES` và scoreboard thấy các byte còn lại bị ghi đè. |
| `vivado_ahb2axi_rand_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L198)) | 1 active master / 1 active slave | Chạy test dựng sẵn `ahb_rand_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L106)) của VIP trên testbench này: burst ngẫu nhiên đủ mọi loại và kích thước, có BUSY, chạy đồng thời trên mọi master, mỗi master trong một phần riêng của cửa sổ bộ nhớ. |
| `vivado_ahb2axi_stress_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L199)) | 1 active master / 1 active slave | Chạy test dựng sẵn `ahb_stress_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L152)) của VIP trên testbench này: 400 burst ngẫu nhiên có BUSY và IDLE giữa các burst, trong khi các slave chủ động của VIP chèn 0–3 chu kỳ chờ. |
| `vivado_ahb2axi_error_resp_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L200)) | 1 active master / 1 active slave | Chạy test dựng sẵn `ahb_error_resp_test` ([ahb/tests/ahb_generic_tests.sv](../ahb/tests/ahb_generic_tests.sv#L182)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả ERROR hai chu kỳ cho khoảng 20% số transfer. |

Base test: `vivado_ahb2axi_base_test` ([vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/ahblite_axi_bridge_0/sim/vivado_ip_tests.sv#L5)) (kế thừa `ahb_base_test` ([ahb/tests/ahb_base_test.sv](../ahb/tests/ahb_base_test.sv#L6)))

#### axi_ahblite_bridge_0

Top: `tb_top` ([vivado_ip/axi_ahblite_bridge_0/sim/tb_top.sv](../vivado_ip/axi_ahblite_bridge_0/sim/tb_top.sv#L10)) — Master AXI của VIP nối với cầu nối AXI4 → AHB-Lite của Vivado, phía sau là slave AHB của VIP làm bộ nhớ.
Script: [vivado_ip/axi_ahblite_bridge_0/sim/run_questa.bat](../vivado_ip/axi_ahblite_bridge_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_ahblite_bridge_0/sim/cov_exclude.do](../vivado_ip/axi_ahblite_bridge_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi2ahb_smoke_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L50)) | 1 active master / 1 active slave | Ghi rồi đọc lại một word, một burst INCR4 và một burst WRAP4 qua cầu nối AXI → AHB-Lite. |
| `vivado_axi2ahb_rw_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L62)) | 1 active master / 1 active slave | 40 burst toàn độ rộng ngẫu nhiên (INCR hoặc WRAP, 1–16 beat, ID ngẫu nhiên), mỗi burst ghi rồi đọc lại. |
| `vivado_axi2ahb_err_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L79)) | 1 active master / 1 active slave | Slave AHB trả ERROR, cầu nối phải chuyển thành SLVERR trên AXI. |
| `vivado_axi2ahb_narrow_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L102)) (*) | 1 active master / 1 active slave | Ghi rồi đọc lại một byte ở các offset 1–3 bằng transfer AXI hẹp. IP được sinh không hỗ trợ burst hẹp: cầu nối giữ HSIZE là byte nhưng phát HADDR căn theo word, nên byte rơi vào byte lane 0 và giá trị đọc về sai. |
| `vivado_axi2ahb_rand_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L163)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi2ahb_stress_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L164)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi2ahb_error_resp_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L165)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

Base test: `vivado_axi2ahb_base_test` ([vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_ahblite_bridge_0/sim/vivado_ip_tests.sv#L4)) (kế thừa `vivado_axi_base_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L7)))

#### axi_apb_bridge_0

Top: `tb_top` ([vivado_ip/axi_apb_bridge_0/sim/tb_top.sv](../vivado_ip/axi_apb_bridge_0/sim/tb_top.sv#L10)) — Master AXI của VIP nối với cầu nối AXI4-Lite → APB3 của Vivado; slave APB 1 là slave APB của VIP làm bộ nhớ.
Script: [vivado_ip/axi_apb_bridge_0/sim/run_questa.bat](../vivado_ip/axi_apb_bridge_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_apb_bridge_0/sim/cov_exclude.do](../vivado_ip/axi_apb_bridge_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi2apb_smoke_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L44)) | 1 active master / 1 active slave | Ghi rồi đọc lại bốn word qua cầu nối AXI4-Lite → APB3. |
| `vivado_axi2apb_rw_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L57)) | 1 active master / 1 active slave | Ghi rồi đọc lại 40 word ngẫu nhiên. |
| `vivado_axi2apb_slverr_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L73)) | 1 active master / 1 active slave | Slave APB trả PSLVERR, cầu nối phải chuyển thành SLVERR trên AXI. |
| `vivado_axi2apb_wait_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L97)) | 1 active master / 1 active slave | Giống `vivado_axi2apb_rw_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L57)) nhưng slave APB chèn 0–5 chu kỳ chờ. |
| `vivado_axi2apb_rand_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L130)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi2apb_stress_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L132)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi2apb_error_resp_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L131)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

Base test: `vivado_axi2apb_base_test` ([vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_apb_bridge_0/sim/vivado_ip_tests.sv#L4)) (kế thừa `vivado_axi_base_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L7)))

#### axi_crossbar_0

Top: `tb_top` ([vivado_ip/axi_crossbar_0/sim/tb_top.sv](../vivado_ip/axi_crossbar_0/sim/tb_top.sv#L9)) — Master AXI của VIP nối với crossbar 1×2 của Vivado, hai cổng ra là hai slave AXI của VIP làm bộ nhớ.
Script: [vivado_ip/axi_crossbar_0/sim/run_questa.bat](../vivado_ip/axi_crossbar_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_crossbar_0/sim/cov_exclude.do](../vivado_ip/axi_crossbar_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | 1 active master / 2 active slave | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | 1 active master / 2 active slave | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | 1 active master / 2 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_xbar_decerr_test` ([vivado_ip/axi_crossbar_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_crossbar_0/sim/vivado_ip_tests.sv#L4)) | 1 active master / 2 active slave | Truy cập một beat và burst ra ngoài cả hai cửa sổ của crossbar, có back-pressure BREADY/RREADY và khoảng trống WVALID; crossbar phải trả DECERR và không chuyển giao dịch tới slave nào. |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | 1 active master / 2 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | 1 active master / 2 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

#### axi_data_fifo_0

Top: `tb_top` ([vivado_ip/common/tb_axi_path.sv](../vivado_ip/common/tb_axi_path.sv#L17)) — Testbench chung cho IP AXI của Vivado có một cổng vào và một cổng ra (register slice, data FIFO, MMU, bộ chuyển độ rộng): master AXI của VIP ở cổng vào, slave AXI của VIP làm bộ nhớ ở cổng ra.
Script: [vivado_ip/axi_data_fifo_0/sim/run_questa.bat](../vivado_ip/axi_data_fifo_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_data_fifo_0/sim/cov_exclude.do](../vivado_ip/axi_data_fifo_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | 1 active master / 1 active slave | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | 1 active master / 1 active slave | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi_regression_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L129)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) của VIP trên testbench này: toàn bộ thư viện sequence của AXI VIP qua `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)). |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

#### axi_dwidth_converter_0

Top: `tb_top` ([vivado_ip/common/tb_axi_path.sv](../vivado_ip/common/tb_axi_path.sv#L17)) — Testbench chung cho IP AXI của Vivado có một cổng vào và một cổng ra (register slice, data FIFO, MMU, bộ chuyển độ rộng): master AXI của VIP ở cổng vào, slave AXI của VIP làm bộ nhớ ở cổng ra.
Script: [vivado_ip/axi_dwidth_converter_0/sim/run_questa.bat](../vivado_ip/axi_dwidth_converter_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_dwidth_converter_0/sim/cov_exclude.do](../vivado_ip/axi_dwidth_converter_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | 1 active master / 1 active slave | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | 1 active master / 1 active slave | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_dwidth_narrow_test` ([vivado_ip/axi_dwidth_converter_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_dwidth_converter_0/sim/vivado_ip_tests.sv#L4)) | 1 active master / 1 active slave | Burst byte và halfword ở mọi offset, burst word bắt đầu ở nửa trên của word 64 bit, cùng các burst WRAP4 và WRAP8 qua bộ chuyển 32 → 64 bit. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

#### axi_mmu_0

Top: `tb_top` ([vivado_ip/common/tb_axi_path.sv](../vivado_ip/common/tb_axi_path.sv#L17)) — Testbench chung cho IP AXI của Vivado có một cổng vào và một cổng ra (register slice, data FIFO, MMU, bộ chuyển độ rộng): master AXI của VIP ở cổng vào, slave AXI của VIP làm bộ nhớ ở cổng ra.
Script: [vivado_ip/axi_mmu_0/sim/run_questa.bat](../vivado_ip/axi_mmu_0/sim/run_questa.bat) · loại trừ coverage: [vivado_ip/axi_mmu_0/sim/cov_exclude.do](../vivado_ip/axi_mmu_0/sim/cov_exclude.do)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | 1 active master / 1 active slave | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | 1 active master / 1 active slave | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi_regression_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L129)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) của VIP trên testbench này: toàn bộ thư viện sequence của AXI VIP qua `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)). |
| `vivado_mmu_decerr_test` ([vivado_ip/axi_mmu_0/sim/vivado_ip_tests.sv](../vivado_ip/axi_mmu_0/sim/vivado_ip_tests.sv#L4)) | 1 active master / 1 active slave | Truy cập một beat và burst ra ngoài dải của MMU, rồi chạy lưu lượng ngẫu nhiên trong và ngoài dải cùng lúc với nhiều giao dịch đang chờ; MMU phải tự trả DECERR mà không chuyển giao dịch xuống slave. |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

#### axi_register_slice_0

Top: `tb_top` ([vivado_ip/common/tb_axi_path.sv](../vivado_ip/common/tb_axi_path.sv#L17)) — Testbench chung cho IP AXI của Vivado có một cổng vào và một cổng ra (register slice, data FIFO, MMU, bộ chuyển độ rộng): master AXI của VIP ở cổng vào, slave AXI của VIP làm bộ nhớ ở cổng ra.
Script: [vivado_ip/axi_register_slice_0/sim/run_questa.bat](../vivado_ip/axi_register_slice_0/sim/run_questa.bat)

| Test | VIP: master / slave | Mô tả |
|:---|:---|:---|
| `vivado_axi_smoke_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L62)) | 1 active master / 1 active slave | Ghi rồi đọc lại một word và một burst INCR4 ở mọi cửa sổ slave, có tự kiểm tra. |
| `vivado_axi_rw_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L82)) | 1 active master / 1 active slave | Nhiều cặp ghi rồi đọc lại có tự kiểm tra, với loại burst, độ dài, kích thước, offset và ID ngẫu nhiên. |
| `vivado_axi_rand_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L126)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_rand_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L120)) của VIP trên testbench này: burst ngẫu nhiên FIXED/INCR/WRAP với nhiều giao dịch đang chờ, chạy trên mọi master trong các cửa sổ bộ nhớ. |
| `vivado_axi_regression_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L129)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_regression_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L140)) của VIP trên testbench này: toàn bộ thư viện sequence của AXI VIP qua `axi_regression_vseq` ([axi/sv/seq_lib/axi_vseq_lib.sv](../axi/sv/seq_lib/axi_vseq_lib.sv#L48)). |
| `vivado_axi_stress_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L127)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_stress_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L197)) của VIP trên testbench này: tải nặng gồm burst tới 64 beat với nhiều ID, back-pressure ở master, slave VIP trả lời trễ, không theo thứ tự, xen kẽ dữ liệu đọc và hạ WREADY. |
| `vivado_axi_error_resp_test` ([vivado_ip/common/vivado_axi_tests.sv](../vivado_ip/common/vivado_axi_tests.sv#L128)) | 1 active master / 1 active slave | Chạy test dựng sẵn `axi_error_resp_test` ([axi/tests/axi_generic_tests.sv](../axi/tests/axi_generic_tests.sv#L227)) của VIP trên testbench này: burst ngẫu nhiên trong khi các slave chủ động của VIP trả SLVERR cho khoảng 20% số giao dịch. |

## Thứ tự đọc source

1. `<p>_base_test.sv`: helper và knob.
2. `<p>_generic_tests.sv`: các test dựng sẵn, mỗi test chỉ vài dòng `body()`.
3. `seq_lib/`: `ahb_master_seq_lib.sv` (AHB) hoặc từng file `*_master_*_seq.sv` (APB, AXI); tham số được chú thích ngay trên mỗi class.
4. Các test còn lại chủ yếu là biến thể cấu hình của những phần trên.
5. Một suite benchmark hoặc IP: mở script `run_*.bat` (danh sách test, lệnh biên dịch), rồi testbench top (interface, DUT, harness) và file test (base test của DUT, các test riêng, các dòng `VIP_TEST_ON`).
