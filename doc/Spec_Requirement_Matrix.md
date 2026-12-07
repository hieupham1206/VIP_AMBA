# Ma trận yêu cầu của đặc tả và kiểm tra của VIP

Mỗi dòng là một yêu cầu chuẩn tắc (bắt buộc hoặc khuyến nghị) của đặc tả; các yêu cầu cùng một câu hoặc cùng một ý của đặc tả được gộp làm một dòng. Cột **Bên**: M master, S slave, IC interconnect/decoder, SYS hệ thống, T testbench (bộ tạo clock, reset), CFG cấu hình. Cột **Trạng thái**: *quy tắc* (protocol checker hoặc SVA), *môi trường hệ thống* (scoreboard end-to-end hoặc kiểm tra trên nhiều bus), *gián tiếp* (chỉ phát hiện được qua giới hạn thời gian chờ), *chưa kiểm tra* (quan sát được nhưng VIP chưa kiểm tra), *không quan sát được* (bên trong một khối, định thời, ý định của người thiết kế, hoặc cấu hình hệ thống), *ngoài phạm vi*.

## Tổng hợp

| Đặc tả | Yêu cầu | Bắt buộc / khuyến nghị | Quan sát được tại giao diện | Được kiểm tra | Gián tiếp | Chưa kiểm tra | Không quan sát được | Ngoài phạm vi |
|:---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| APB, ARM IHI 0024C | 15 | 12 / 3 | 14 | 14 | 0 | 0 | 1 | 0 |
| AHB-Lite, ARM IHI 0033A | 40 | 36 / 4 | 31 | 28 | 1 | 2 | 9 | 0 |
| AXI4 / AXI4-Lite, ARM IHI 0022E | 63 | 57 / 6 | 50 | 48 | 1 | 1 | 11 | 2 |
| **Tổng** | **118** | 105 / 13 | **95** | **90** | 2 | 3 | 21 | 2 |


## APB, ARM IHI 0024C

| Mã | Mục | Loại | Bên | Yêu cầu | Trạng thái | Quy tắc / cơ chế |
|:---|:---|:---:|:---:|:---|:---|:---|
| APB-01 | 2.1, 2.1.1 | bắt buộc | CFG | PADDR tối đa 32 bit; PWDATA, PRDATA tối đa 32 bit | quy tắc | `APB_BUS_WIDTH` |
| APB-02 | 2.1, 3.2 | bắt buộc | M | PSTRB không được tích cực trong transfer đọc | quy tắc | `PSTRB_READ_ZERO` |
| APB-03 | 2.1, 4.1 | bắt buộc | IC | Mỗi slave có một PSELx riêng; một transfer chỉ chọn một slave | môi trường hệ thống | `APB_PSEL_ONEHOT` |
| APB-04 | 3.1.1, 4.1 | bắt buộc | M | SETUP kéo dài đúng một chu kỳ (PSEL=1, PENABLE=0) rồi luôn sang ACCESS | quy tắc | `SETUP_TO_ACCESS, PENABLE_SETUP_DEASSERT` |
| APB-05 | 3.1.1 | bắt buộc | M | PADDR, PWDATA và tín hiệu điều khiển giữ hợp lệ tới khi transfer hoàn tất | quy tắc | `PADDR/PWRITE/PWDATA/PPROT/PSTRB_STABLE_IN_ACCESS` |
| APB-06 | 4.1 | bắt buộc | M | Địa chỉ, chiều ghi, select và dữ liệu ghi ổn định từ SETUP sang ACCESS | quy tắc | `PADDR_STABLE_IN_ACCESS (checker và SVA)` |
| APB-07 | 3.1.2, 3.3.2 | bắt buộc | M | Khi PREADY thấp: PADDR, PWRITE, PSEL, PENABLE, PWDATA, PSTRB, PPROT không đổi | quy tắc | `*_STABLE_IN_ACCESS, TRANSFER_ABORTED` |
| APB-08 | 3.1.1 | bắt buộc | M | PENABLE hạ ở cuối transfer; PSEL hạ trừ khi transfer kế tiếp tới cùng slave | quy tắc | `PENABLE_ONE_CYCLE` |
| APB-09 | 3.1.2 | khuyến nghị | M | Sau transfer, địa chỉ và chiều ghi nên giữ nguyên tới lần truy cập kế tiếp | quy tắc | `IDLE_ADDR_HOLD` |
| APB-10 | 3.3.1 | bắt buộc | S | Slave cung cấp dữ liệu đọc trước khi transfer đọc kết thúc (trừ khi báo lỗi, 3.4) | quy tắc | `NO_X_PRDATA` |
| APB-11 | 3.4 | khuyến nghị | S | PSLVERR nên thấp khi không được lấy mẫu (PSEL, PENABLE hoặc PREADY thấp) | quy tắc | `PSLVERR_OUTSIDE_ACCESS, PSLVERR_BEFORE_PREADY` |
| APB-12 | 3.5 | khuyến nghị | M | Truy cập nên được đánh dấu là dữ liệu (PPROT[2]=0) trừ khi biết chắc là lệnh | không quan sát được |  |
| APB-13 | 4.1 | bắt buộc | M | Ở IDLE, PSEL và PENABLE thấp; PENABLE chỉ tích cực cùng PSEL | quy tắc | `PSEL_MINIMUM_SETUP, PENABLE_ONE_CYCLE` |
| APB-14 | 4.1 | bắt buộc | M | Bus ở lại ACCESS khi PREADY thấp; rời ACCESS khi PREADY cao | quy tắc | `TRANSFER_ABORTED` |
| APB-15 | 4.1 | bắt buộc | M | IDLE là trạng thái mặc định: PSEL và PENABLE thấp trong reset | quy tắc | `RESET_VALUES_PSEL, RESET_VALUES_PENABLE` |

## AHB-Lite, ARM IHI 0033A

| Mã | Mục | Loại | Bên | Yêu cầu | Trạng thái | Quy tắc / cơ chế |
|:---|:---|:---:|:---:|:---|:---|:---|
| AHB-01 | 1.2, 4.1 | bắt buộc | S | Slave không kéo dài pha địa chỉ; lấy mẫu HSELx, địa chỉ, điều khiển khi HREADY cao | không quan sát được |  |
| AHB-02 | 1.1.3, 1.1.4, 1.3 | bắt buộc | IC | Có một decoder và một multiplexor trung tâm khi có từ hai slave; interconnect nhiều lớp phân xử slave | không quan sát được |  |
| AHB-03 | 2.2, 3.1 | bắt buộc | M | HWRITE không đổi trong một burst | quy tắc | `BURST_HWRITE_CONST` |
| AHB-04 | 2.4 | bắt buộc | IC | HSELx là giải mã tổ hợp của địa chỉ; tín hiệu điều khiển multiplexor được đưa sang pha dữ liệu | không quan sát được |  |
| AHB-05 | 3.1, 6.1.2 | bắt buộc | S | Slave cung cấp dữ liệu đọc hợp lệ trên các byte lane được dùng ở chu kỳ cuối khi response OKAY | quy tắc | `NO_X_HRDATA` |
| AHB-06 | 3.1, 6.1.1 | bắt buộc | M | Master giữ HWDATA ổn định trong các chu kỳ chờ của pha dữ liệu ghi | quy tắc | `HWDATA_STABLE, NO_X_HWDATA` |
| AHB-07 | 3.2, 3.3 | khuyến nghị | M | Nên kết thúc chuỗi locked bằng một transfer IDLE | quy tắc | `HMASTLOCK_IDLE_AFTER` |
| AHB-08 | 3.2 | bắt buộc | S | Slave trả OKAY không chờ cho transfer IDLE và BUSY | quy tắc | `IDLE_BUSY_ZERO_WAIT` |
| AHB-09 | 3.2 | bắt buộc | M | Transfer BUSY mang địa chỉ và điều khiển của beat kế tiếp | quy tắc | `BURST_ADDR_SEQ, BURST_*_CONST` |
| AHB-10 | 3.2, 3.5.1 | bắt buộc | M | Chỉ burst không định độ dài được kết thúc bằng BUSY; burst cố định kết thúc bằng SEQ | quy tắc | `BURST_BUSY_AFTER_LAST, HTRANS_BUSY_TO_NONSEQ_IDLE` |
| AHB-11 | 3.2 | bắt buộc | M | SEQ: điều khiển giống transfer trước, địa chỉ tăng theo HSIZE (quay vòng với WRAP) | quy tắc | `BURST_ADDR_SEQ, HTRANS_IDLE_TO_SEQ` |
| AHB-12 | 2.2, 3.3 | bắt buộc | M | HMASTLOCK có định thời như địa chỉ và điều khiển | quy tắc | `CTRL_STABLE_HMASTLOCK, NO_X_HMASTLOCK` |
| AHB-13 | 3.3 | bắt buộc | S | Slave được nhiều master truy cập phải hiện thực HMASTLOCK | không quan sát được |  |
| AHB-14 | 3.4, 6.2.3 | bắt buộc | M | Kích thước transfer không vượt độ rộng bus dữ liệu | quy tắc | `HSIZE_LIMIT` |
| AHB-15 | 3.4 | bắt buộc | M | HSIZE không đổi trong một burst | quy tắc | `BURST_HSIZE_CONST` |
| AHB-16 | 3.5 | bắt buộc | M | Burst INCR không được vượt biên 1KB | quy tắc | `BURST_1KB_BOUNDARY` |
| AHB-17 | 3.5 | bắt buộc | M | Mọi transfer của burst căn theo kích thước | quy tắc | `ALIGNMENT` |
| AHB-18 | 3.5 | bắt buộc | M | Địa chỉ của transfer IDLE cũng phải căn theo kích thước | quy tắc | `IDLE_ALIGNMENT` |
| AHB-19 | 3.5.1 | bắt buộc | M | Không có BUSY ngay sau burst SINGLE; SINGLE được theo sau bởi IDLE hoặc NONSEQ | quy tắc | `HTRANS_BUSY_OUTSIDE_BURST, HTRANS_SEQ_OUTSIDE_BURST` |
| AHB-20 | 3.5.2 | bắt buộc | M | Master không kết thúc burst sớm (trừ sau response ERROR; interconnect nhiều lớp được phép) | quy tắc | `BURST_EARLY_TERM, BURST_LENGTH` |
| AHB-21 | 3.5.2 | bắt buộc | S | Slave hoạt động đúng khi burst không được hoàn tất | không quan sát được |  |
| AHB-22 | 3.6.1 | bắt buộc | M | Trong chu kỳ chờ, HTRANS chỉ đổi IDLE→NONSEQ hoặc BUSY→SEQ (BUSY→bất kỳ với INCR), sau đó giữ nguyên | quy tắc | `CTRL_STABLE` |
| AHB-23 | 3.6.2 | bắt buộc | M | Trong chu kỳ chờ, địa chỉ chỉ đổi một lần (từ IDLE) hoặc sau ERROR | quy tắc | `ADDR_STABLE` |
| AHB-24 | 3.7 | bắt buộc | M | HPROT có định thời như địa chỉ và không đổi trong burst | quy tắc | `CTRL_STABLE_HPROT, BURST_HPROT_CONST` |
| AHB-25 | 3.7 | khuyến nghị | M | Master không có thông tin bảo vệ chính xác nên dùng HPROT=0011 | không quan sát được |  |
| AHB-26 | 4.1 | bắt buộc | IC | Vùng địa chỉ nhỏ nhất của một slave là 1KB | chưa kiểm tra |  |
| AHB-27 | 4.1.1 | bắt buộc | IC | Default slave: ERROR cho NONSEQ/SEQ tới vùng trống, OKAY không chờ cho IDLE/BUSY | môi trường hệ thống | `scoreboard hệ thống (truy cập ngoài address map), IDLE_BUSY_ZERO_WAIT` |
| AHB-28 | 5.1, 5.1.2 | bắt buộc | S | Slave trả response cho mọi transfer, với số chu kỳ chờ tối đa xác định trước | gián tiếp | `HREADY_TIMEOUT` |
| AHB-29 | 5.1, 5.1.3 | bắt buộc | S | ERROR cần hai chu kỳ, HREADY cao ở chu kỳ thứ hai | quy tắc | `ERROR_CYCLE1, ERROR_CYCLE2_READY, ERROR_CYCLE2_RESP` |
| AHB-30 | 5.1.2, 5.1.3 | bắt buộc | S | Trong các chu kỳ chờ trước khi hoàn tất, HRESP là OKAY | quy tắc | `ERROR_CYCLE2_READY` |
| AHB-31 | 5.1.2 | khuyến nghị | S | Slave không nên chèn quá 16 chu kỳ chờ | quy tắc | `HREADY_MAX_WAIT` |
| AHB-32 | 5.1.3 | bắt buộc | M | Sau chu kỳ ERROR thứ nhất, master huỷ (IDLE) hoặc giữ nguyên transfer đang chờ | quy tắc | `ERROR_CYCLE2_HTRANS` |
| AHB-33 | 6.1.3 | bắt buộc | SYS | Mọi khối trong hệ dùng cùng endianness | không quan sát được |  |
| AHB-34 | 6.2 | bắt buộc | CFG | Bus dữ liệu rộng 8, 16, 32, 64, 128, 256, 512 hoặc 1024 bit | quy tắc | `AHB_BUS_WIDTH` |
| AHB-35 | 6.2 | khuyến nghị | CFG | Nên dùng bus dữ liệu rộng tối thiểu 32 bit | chưa kiểm tra |  |
| AHB-36 | 6.2 | bắt buộc | S | Bên nhận lấy dữ liệu từ đúng byte lane | môi trường hệ thống | `scoreboard (đối chiếu theo byte)` |
| AHB-37 | 7.1.1 | bắt buộc | T | Đầu vào lấy mẫu ở sườn lên HCLK; đầu ra đổi sau sườn lên | không quan sát được |  |
| AHB-38 | 7.1.2 | bắt buộc | T | Reset có thể bật bất đồng bộ nhưng nhả đồng bộ sau sườn lên HCLK | không quan sát được |  |
| AHB-39 | 7.1.2 | bắt buộc | M | Trong reset, master giữ HTRANS là IDLE và địa chỉ, điều khiển ở mức hợp lệ | quy tắc | `RESET_VALUES_HTRANS, RESET_VALUES_CTRL` |
| AHB-40 | 7.1.2 | bắt buộc | S | Trong reset, slave giữ HREADYOUT cao | quy tắc | `RESET_VALUES_HREADY` |

## AXI4 / AXI4-Lite, ARM IHI 0022E

| Mã | Mục | Loại | Bên | Yêu cầu | Trạng thái | Quy tắc / cơ chế |
|:---|:---|:---:|:---:|:---|:---|:---|
| AXI-01 | A3.1.2 | bắt buộc | T | Đầu ra đổi sau sườn lên ACLK; không có đường tổ hợp giữa đầu vào và đầu ra | không quan sát được |  |
| AXI-02 | A3.1.2 | bắt buộc | T | ARESETn nhả đồng bộ với sườn lên ACLK | không quan sát được |  |
| AXI-03 | A3.1.2 | bắt buộc | M | Trong reset, master giữ ARVALID, AWVALID, WVALID thấp | quy tắc | `AXI_ERRM_*VALID_RESET` |
| AXI-04 | A3.1.2 | bắt buộc | S | Trong reset, slave giữ RVALID, BVALID thấp | quy tắc | `AXI_ERRS_*VALID_RESET` |
| AXI-05 | A3.1.2 | bắt buộc | M | VALID chỉ được lên từ sườn ACLK đầu tiên sau khi ARESETn cao | quy tắc | `RESET_EXIT_VALID` |
| AXI-06 | A3.2.1 | bắt buộc | M,S | Nguồn giữ thông tin ổn định tới khi handshake xảy ra (cả năm kênh) | quy tắc | `*_STABLE_* (39 tín hiệu)` |
| AXI-07 | A3.2.1 | bắt buộc | M,S | VALID đã bật phải giữ tới handshake | quy tắc | `AW/W/AR/B/R_STABLE` |
| AXI-08 | A3.2.1, A3.3.1 | bắt buộc | M,S | VALID không được phụ thuộc READY (nguồn không chờ READY rồi mới bật VALID) | gián tiếp | `*_TIMEOUT, B/R_RESP_TIMEOUT` |
| AXI-09 | A3.2.2 | khuyến nghị | S | Nên để AWREADY, ARREADY mặc định ở mức cao | chưa kiểm tra |  |
| AXI-10 | A3.2.2 | bắt buộc | M | Master bật WLAST ở beat ghi cuối của burst | quy tắc | `WLAST_POSITION, WLAST_NOT_EARLY, WLAST_MATCH_AWLEN` |
| AXI-11 | A3.2.2 | bắt buộc | S | RVALID chỉ được bật để đáp ứng một yêu cầu đọc | quy tắc | `R_BEFORE_AR, RID_MATCH` |
| AXI-12 | A3.2.2 | bắt buộc | S | Slave bật RLAST ở beat đọc cuối của burst | quy tắc | `RLAST_POSITION, RLAST_NOT_EARLY` |
| AXI-13 | A3.3, A3.3.1 | bắt buộc | S | Write response đi sau beat ghi cuối (WLAST) của chính transaction đó | quy tắc | `B_BEFORE_WLAST, B_SAME_CYCLE_WLAST` |
| AXI-14 | A3.3.1 | bắt buộc | S | BVALID chỉ sau handshake AW của transaction (AXI4) | quy tắc | `B_BEFORE_AW, B_SAME_CYCLE_AW, BID_MATCH` |
| AXI-15 | A3.3, A3.3.1 | bắt buộc | S | Dữ liệu đọc đi sau handshake AR của nó | quy tắc | `R_BEFORE_AR, R_SAME_CYCLE_AR` |
| AXI-16 | A3.4.1 | bắt buộc | M | Burst không vượt biên 4KB | quy tắc | `AW_4KB, AR_4KB` |
| AXI-17 | A3.4.1 | bắt buộc | M | Burst WRAP dài 2, 4, 8 hoặc 16 | quy tắc | `AW/AR_WRAP_LEN` |
| AXI-18 | A3.4.1 | bắt buộc | M | Burst FIXED (và WRAP) không quá 16 beat; chỉ INCR tới 256 beat | quy tắc | `AW/AR_FIXED_LEN` |
| AXI-19 | A3.4.1 | bắt buộc | M | Địa chỉ đầu của burst WRAP căn theo kích thước | quy tắc | `AW/AR_WRAP_ALIGN` |
| AXI-20 | A3.4.1 | bắt buộc | M | Kích thước transfer không vượt độ rộng bus | quy tắc | `AW/AR_SIZE_LIMIT` |
| AXI-21 | A3.4.1 | bắt buộc | M | Mã AxBURST 0b11 dự trữ | quy tắc | `AW/AR_NO_RSVD_BURST` |
| AXI-22 | A3.4.1 | bắt buộc | M,S | Không kết thúc burst sớm: master hoàn tất mọi beat ghi và nhận mọi beat đọc | quy tắc | `WLAST_*, RLAST_*, EOS_WDATA/WRITE/READ_OUTSTANDING` |
| AXI-23 | A3.4.3 | bắt buộc | M | WSTRB chỉ được bật ở các byte lane chứa dữ liệu hợp lệ (khớp địa chỉ và kích thước) | quy tắc | `WSTRB_ACTIVE_LANES` |
| AXI-24 | A3.4.3 | khuyến nghị | M | Khi WVALID thấp, WSTRB nên thấp hoặc giữ giá trị trước | quy tắc | `WSTRB_IDLE` |
| AXI-25 | A3.4.4 | bắt buộc | S | Đủ số beat dữ liệu được thực hiện kể cả khi báo lỗi | quy tắc | `RLAST_POSITION, WLAST_POSITION` |
| AXI-26 | A3.4.4 | bắt buộc | IC | Interconnect không giải mã được địa chỉ phải trả DECERR | môi trường hệ thống | `scoreboard hệ thống (truy cập ngoài address map)` |
| AXI-27 | A3.4.4 | khuyến nghị | S | Chỉ dùng response lỗi cho tình huống lỗi | không quan sát được |  |
| AXI-28 | A3.4.4, A7.2 | bắt buộc | S | EXOKAY chỉ dành cho exclusive access | quy tắc | `BRESP_EXOKAY_MATCH, RRESP_EXOKAY_MATCH` |
| AXI-29 | A4.4 | bắt buộc | M | Các mã AxCACHE dự trữ không được dùng | quy tắc | `AW_CACHE_RSVD, AR_CACHE_RSVD` |
| AXI-30 | A4.4.1, A4.6 | bắt buộc | IC | Hành vi theo loại bộ nhớ (response từ đích cuối, không gộp, không đọc trước, đẩy write kịp thời) | không quan sát được |  |
| AXI-31 | A4.5 | bắt buộc | SYS | Mọi master có cùng cách nhìn về tính cacheable của một vùng nhớ | không quan sát được |  |
| AXI-32 | A4.7 | khuyến nghị | M | AxPROT[2] nên chỉ truy cập dữ liệu trừ khi biết chắc là lệnh | không quan sát được |  |
| AXI-33 | A5.1, A5.3 | bắt buộc | S | Slave phản ánh ID nhận được trên BID, RID | quy tắc | `BID_MATCH, RID_MATCH` |
| AXI-34 | A5.3 | bắt buộc | S,IC | Dữ liệu đọc cùng ARID trả về theo thứ tự phát địa chỉ | quy tắc | `RLAST_POSITION (theo ID), scoreboard` |
| AXI-35 | A5.3 | bắt buộc | S,IC | Các write cùng AWID hoàn tất theo thứ tự phát địa chỉ | môi trường hệ thống | `scoreboard (dữ liệu chồng lấn)` |
| AXI-36 | A5.3.2, A5.4 | bắt buộc | M | AXI4: dữ liệu ghi theo thứ tự địa chỉ, các beat của một transaction liên tiếp | quy tắc | `WLAST_POSITION, WSTRB_ACTIVE_LANES` |
| AXI-37 | A5.3.6 | bắt buộc | M | Master tự đảm bảo thứ tự giữa đọc và ghi bằng cách chờ hoàn tất | không quan sát được |  |
| AXI-38 | A7.2.2 | bắt buộc | M | Không bắt đầu exclusive write trước khi exclusive read hoàn tất | quy tắc | `EXCL_WR_BEFORE_RD_DONE` |
| AXI-39 | A7.2.2 | khuyến nghị | M | Không thực hiện exclusive write khi exclusive read nhận OKAY | quy tắc | `EXCL_WR_AFTER_RD_OKAY` |
| AXI-40 | A7.2.2, A7.2.5 | bắt buộc | S | Slave không hỗ trợ exclusive trả OKAY cho cả exclusive read và write | quy tắc | `EXCL_WR_EXOKAY_RD_OKAY` |
| AXI-41 | A7.2.3 | bắt buộc | S | Exclusive write sau khi vị trí bị ghi hoặc monitor bị đặt lại phải nhận OKAY | quy tắc | `EXCL_EXOKAY_AFTER_CONFLICT, EXCL_WR_EXOKAY_NO_RD` |
| AXI-42 | A7.2.3 | bắt buộc | S | Exclusive write thất bại không được cập nhật bộ nhớ | môi trường hệ thống | `scoreboard` |
| AXI-43 | A7.2.4 | bắt buộc | M | Địa chỉ, kích thước, độ dài của exclusive write trùng exclusive read cùng ID | quy tắc | `EXCL_WR_MATCH` |
| AXI-44 | A7.2.4 | bắt buộc | M | Các tín hiệu điều khiển của exclusive read và write giống nhau | quy tắc | `EXCL_WR_CTRL_MATCH` |
| AXI-45 | A7.2.4 | bắt buộc | M | Địa chỉ exclusive căn theo tổng số byte | quy tắc | `AW/AR_EXCL_ALIGN` |
| AXI-46 | A7.2.4 | bắt buộc | M | Số byte của exclusive là luỹ thừa của 2, tối đa 128 | quy tắc | `AW/AR_EXCL_SIZE` |
| AXI-47 | A7.2.4 | bắt buộc | M | Burst exclusive không quá 16 beat | quy tắc | `AW/AR_EXCL_LEN` |
| AXI-48 | A7.2.4 | bắt buộc | M | AxCACHE của exclusive không được là Cacheable | quy tắc | `AW/AR_EXCL_CACHEABLE` |
| AXI-49 | A8.1.2 | bắt buộc | M | Master không tự tạo được QoS dùng giá trị mặc định | không quan sát được |  |
| AXI-50 | A8.2.1 | bắt buộc | M,IC | AxREGION không đổi trong một vùng 4KB | quy tắc | `AXREGION_4KB_CONST` |
| AXI-51 | A8.2.1 | bắt buộc | IC | AxREGION chỉ có ở giao diện sau bộ giải mã; slave một giao diện dùng giá trị mặc định | không quan sát được |  |
| AXI-52 | A8.3.2 | khuyến nghị | SYS | Không nên dùng tín hiệu USER | không quan sát được |  |
| AXI-53 | A10.1, A10.3 | bắt buộc | M,S | Linh kiện hỗ trợ mọi tổ hợp đầu vào; tín hiệu tuỳ chọn vắng mặt lấy giá trị mặc định | không quan sát được |  |
| AXI-54 | B1.1 | bắt buộc | M | AXI4-Lite: mọi transaction dài một beat | quy tắc | `LITE_AW_LEN, LITE_AR_LEN` |
| AXI-55 | B1.1 | bắt buộc | M | AXI4-Lite: truy cập dùng toàn bộ độ rộng bus | quy tắc | `LITE_AW_SIZE, LITE_AR_SIZE` |
| AXI-56 | B1.1 | bắt buộc | M | AXI4-Lite: burst kiểu INCR | quy tắc | `LITE_AW_BURST, LITE_AR_BURST` |
| AXI-57 | B1.1 | bắt buộc | M,S | AXI4-Lite: không có exclusive access, không có EXOKAY | quy tắc | `LITE_*_LOCK, LITE_BRESP/RRESP_EXOKAY` |
| AXI-58 | B1.1 | bắt buộc | CFG | AXI4-Lite: bus dữ liệu rộng 32 hoặc 64 bit | quy tắc | `LITE_DATA_WIDTH` |
| AXI-59 | B1.1.3 | bắt buộc | M,IC | AXI4-Lite: master và interconnect tạo WSTRB đúng | quy tắc | `WSTRB_ACTIVE_LANES` |
| AXI-60 | B1.2.1 | bắt buộc | S | Slave AXI4-Lite nối với master AXI đầy đủ phản ánh ID | quy tắc | `BID_MATCH, RID_MATCH` |
| AXI-61 | B1.3.1 | bắt buộc | IC | Chuyển đổi AXI sang AXI4-Lite giữ đúng địa chỉ, dữ liệu và gộp response | môi trường hệ thống | `scoreboard hệ thống` |
| AXI-62 | A9 | bắt buộc | M,S | Giao diện tiết kiệm năng lượng (CSYSREQ, CSYSACK, CACTIVE): không có trong VIP | ngoài phạm vi |  |
| AXI-63 | A5.3.2, A7.3 | bắt buộc | M,S | AXI3: xen kẽ dữ liệu ghi (WID) và locked transaction: VIP chỉ hỗ trợ AXI4/AXI4-Lite | ngoài phạm vi |  |
