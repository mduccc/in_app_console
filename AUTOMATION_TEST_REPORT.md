# Báo cáo kiểm thử tự động: In-App Console và các extension chính thức

- **Ngày kiểm thử ban đầu:** 2026-12-09
- **Cập nhật gần nhất:** 2026-12-27. Đã sửa 3 lỗi mức cao và 4 lỗi mức trung bình. Network Inspector giữ lịch sử không giới hạn nhưng danh sách, tìm kiếm và màn hình chi tiết được tải lười (xem mục 4–5). App `example/` bắt `print` và `debugPrint` vào console; đánh lại số phiên bản thành 4.0.0 (cuối mục 4)
- **Nhánh / commit:** `feature/3.2.0`; số liệu ban đầu đo tại `a124022`, các bản sửa nằm trong commit kế tiếp
- **Môi trường:** iPhone 18 Pro Simulator (iOS 27.0), Flutter 3.47.7, **debug mode**
- **Đối tượng:** app `example/`, dùng `in_app_console` 3.2.0 (chưa phát hành, nay đánh số lại thành 4.0.0) cùng 7 extension: Log Statistics, Export Logs, Network Inspector, Device Info, Route Tracker, Performance Overlay, Snapshot

> Số liệu hiệu năng đo ở debug mode trên simulator nên cao hơn release/profile trên thiết bị thật. Hãy so các kịch bản với nhau, không so trực tiếp với ngưỡng 16,7 ms/frame.

## 1. Bộ kiểm thử

### 1.1. Kiểm thử tích hợp (simulator)

| Tệp | Nội dung |
|---|---|
| `example/integration_test/support/harness.dart` | Khởi tạo app, điều hướng, thu thập lỗi (`FlutterError` và lỗi bất đồng bộ), đo hiệu năng (frame timing, heartbeat 4 ms để đo thời gian luồng UI bị chặn, RSS), sinh log |
| `example/integration_test/console_functional_test.dart` | 9 kịch bản chức năng (F1–F7, trong đó F3 và F4 chạy ở cỡ chữ 1.0 và 2.0) |
| `example/integration_test/console_performance_test.dart` | 10 kịch bản hiệu năng (P1–P10) |

Chạy:

```bash
cd example
flutter test integration_test/console_functional_test.dart -d <simulator-id>
flutter test integration_test/console_performance_test.dart -d <simulator-id>
```

Kết quả được in thành các dòng `IAC_ERROR`, `IAC_CHECK` và `IAC_PERF` (định dạng JSON).

Thay đổi kịch bản so với lần chạy đầu:

- **P1:** P1a đo khi overlay ẩn, P1b khi overlay hiện.
- **P9:** từ 200 lên 400 response 200 KB.
- **P10 (mới):** 5.000 request: mở danh sách, gõ tìm kiếm, cuộn.
- **F6:** kiểm tra 500 log mới nhất nằm cuối file, đúng thứ tự (file được rút gọn khi đạt 1.000 dòng).
- **F7, Log Statistics:** xoá lịch sử trước, rồi kỳ vọng đếm đúng 1 log mới.

### 1.2. Unit test và widget test mới

| Tệp | Số test | Nội dung |
|---|---|---|
| `test/in_app_console_screen_test.dart` | 4 | Mở console với lịch sử dài/ngắn, log mới, cuộn lên đầu |
| `packages/iac_statistics_ext/test/iac_statistics_persistence_test.dart` | 3 | Đợt 1.200 log, khởi động lại app, xoá lịch sử |
| `packages/iac_statistics_ext/test/iac_statistics_lifecycle_test.dart` | 1 | Đăng ký lại: mỗi log được đếm và lưu đúng một lần |
| `packages/iac_statistics_ext/test/iac_statistics_panel_test.dart` | 2 | Cỡ chữ 2.0 không tràn; panel tính lại tối đa mỗi 500 ms |
| `packages/iac_performance_overlay_ext/test/iac_performance_capture_data_test.dart` | 6 | Khi nào chạy và dừng đo; `captureData()` lấy mẫu khi cần |
| `packages/iac_performance_overlay_ext/test/iac_performance_lifecycle_test.dart` | 2 | Gỡ thì ẩn overlay; đăng ký lại khôi phục lựa chọn và bật/tắt được |
| `packages/iac_performance_overlay_ext/test/iac_performance_large_text_test.dart` | 1 | Cỡ chữ 2.0 không tràn |
| `packages/iac_network_inspector_ext/test/iac_network_inspector_lifecycle_test.dart` | 3 | Gỡ thì không ghi nhận; đăng ký lại ghi nhận đúng một lần; `maxHistory` |
| `packages/iac_network_inspector_ext/test/iac_network_inspector_large_text_test.dart` | 1 | Cỡ chữ 2.0 không tràn |
| `packages/iac_network_inspector_ext/test/iac_network_inspector_screen_test.dart` | 7 | 5.000 request: chỉ dựng request đang hiện; tìm kiếm debounce; tìm kiếm mở rộng/thu hẹp; tag mới vào bộ lọc; `maxHistory`; body 200 KB vẽ theo dòng; Copy body |
| `packages/iac_export_logs_ext/test/iac_export_logs_lifecycle_test.dart` | 1 | Đăng ký lại không lỗi |
| `packages/iac_device_info_ext/test/iac_device_info_large_text_test.dart` | 1 | Cỡ chữ 2.0 không tràn |
| `packages/iac_route_tracker_ext/test/iac_route_tracker_large_text_test.dart` | 1 | Cỡ chữ 2.0 không tràn |

Mọi test trên đều đạt trên code mới. Những test kiểm tra lỗi đã sửa đều không đạt trên code cũ.

**Kết quả tổng:**

| Bộ | Ban đầu | Hiện tại |
|---|---|---|
| Chức năng (simulator) | Đạt 3/9 | Đạt 4/9 (F1, F2, F5, F6). F3 ×2, F4 ×2 và F7 không đạt **chỉ** do cảnh báo `ListTile` (lỗi chức năng #4, chưa sửa) |
| Hiệu năng (simulator) | Đạt 8/9 | Đạt 8/10. P9 và P10 không đạt **chỉ** do cảnh báo `ListTile` |
| Unit/widget test | – | Core 85/85, Log Statistics 25/25, Performance Overlay 9/9, Network Inspector 15/15, Export Logs 3/3, Device Info 7/7, Route Tracker 4/4, Snapshot 14/14 |

Một số tệp test mẫu có sẵn đã lỗi từ trước, chưa sửa:

- Không biên dịch được: `iac_route_tracker_ext_test.dart`, `iac_performance_overlay_ext_test.dart`, `iac_performance_overlay_ext_method_channel_test.dart`, `iac_export_logs_ext_test.dart`.
- `iac_network_inspector_ext_test.dart` kỳ vọng phiên bản `1.0.0`.

Chạy `flutter test` cho cả package có các tệp này sẽ làm trình biên dịch dừng và kéo theo lỗi tải ở các tệp khác; vì vậy các tệp test mới được chạy riêng.

## 2. Lỗi chức năng

| # | Mức độ | Trạng thái | Lỗi | Bằng chứng (trước khi sửa) | Vị trí và nguyên nhân |
|---|---|---|---|---|---|
| 1 | Cao | **Đã sửa** | Log Statistics làm hỏng file lưu và mất log khi log đến dồn dập | Sau 1.200 log, `iac_stats_logs.jsonl` chỉ còn 61 dòng (kỳ vọng 500), trong đó 36 dòng JSON hỏng; mất 490/500 log mới nhất. Sau 2.000 log, file còn 101 dòng. Danh sách log trong bộ nhớ không bị cắt: `captureData()['total']` = 1.200 | `iac_statistics_extension.dart`. Sau mốc 500, mỗi log gọi `_trimFile()` (đọc toàn bộ file rồi ghi đè), chạy đồng thời với nhau và với `_appendToFile()`. `_logs` chỉ được cắt khi file có hơn 500 dòng |
| 2 | Trung bình | **Đã sửa** | 4/7 extension hỏng khi đăng ký lại sau `unregisterExtension()` | **Export Logs:** `LateInitializationError`. **Network Inspector:** không còn ghi nhận request. **Performance Overlay:** `A ValueNotifier<bool> was used after being disposed`. **Log Statistics:** `Bad state: Cannot add new events after calling close` và ngừng nhận log; khi đăng ký lại còn đếm trùng log | **Export Logs:** `_extensionContext` là `late final`. **Network Inspector:** `onDispose` gỡ interceptor, xoá danh sách Dio và đóng stream. **Performance Overlay:** `onDispose` huỷ `service` và `overlayVisible`. **Log Statistics:** `onDispose` đóng `_controller`; `onInit` đọc lại file và toàn bộ lịch sử |
| 3 | Trung bình | **Đã sửa** | Giao diện tràn ở cỡ chữ 2.0 | Log Statistics tràn 132 px; Performance Overlay 92 px; Route Tracker 87 px; Device Info 72 px; Network Inspector 5,5 px. Widget test (màn hình rộng 393 pt) tìm thêm 3 chỗ: dòng request của Network Inspector (171 px), nút TF-IDF/Pattern (2,3 px) và dòng sức khoẻ module (17 px) của Log Statistics | Các `Row` không có `Expanded`/`Flexible` |
| 4 | Thấp | Chưa sửa | Network Inspector: hiệu ứng khi chạm vào mục trong panel bị che | Flutter báo "ListTile background color or ink splashes may be invisible" mỗi lần panel dựng lại | `iac_network_inspector_extension.dart`: `ListTile` nằm trong `ColoredBox` màu trắng, không có `Material` riêng |

**Đạt:**

- Khởi động: log và request lúc khởi động đều vào console.
- Console: log mới hiện ngay, tìm kiếm, lọc, xem chi tiết, xoá log.
- Chụp 5 snapshot trong lúc log dồn dập: JSON hợp lệ, số log tăng đơn điệu, đủ 5 extension có dữ liệu.
- Lưu lịch sử Log Statistics (F6, sau khi sửa).

## 3. Vấn đề hiệu năng

| # | Mức độ | Trạng thái | Vấn đề | Số đo trước khi sửa | Vị trí và nguyên nhân |
|---|---|---|---|---|---|
| 1 | Rất cao | **Đã sửa** | Mở console với nhiều log làm app đứng | 10.000 log: một frame 8,0 s, UI đứng 10,0 s, RSS +476 MB. Chi phí tăng tuyến tính: 1.000 log 0,8 s; 5.000 log 3,3 s; 10.000 log 9,2 s | `in_app_console_screen.dart`: `jumpTo(maxScrollExtent)` trên `ListView.builder` có chiều cao item thay đổi buộc phải layout toàn bộ item |
| 2 | Cao | **Đã sửa** | Đăng ký Performance Overlay là app vẽ liên tục, kể cả khi overlay ẩn | App không làm gì: 66,6 fps so với 0,3 fps. CPU 1,8% so với 0,4%. `pumpAndSettle` không bao giờ dừng | `onInit` gọi `service.start()` vô điều kiện; `_onFrame` luôn gọi `scheduleFrame()` |
| 3 | Trung bình | **Đã sửa** | Panel Log Statistics giật khi đang mở và lỗi đến dồn dập | 600 lỗi khác nhau: 20/31 frame giật, build p50 21,7 ms, p90 48,5 ms, UI bị chặn 44,1% | `_StatisticsPanelState`: mỗi log gây `setState`, rồi `build` tính lại TF-IDF, time bucket và module health trên toàn bộ log |
| 4 | Trung bình | **Hết** (nhờ bản sửa hiệu năng #1) | Gõ tìm kiếm trong 10.000 log của console bị khựng | Một frame 769 ms, UI đứng 846 ms | Danh sách phải layout lại từ đầu tới vị trí cuộn đang xa |
| 5 | Trung bình | **Xử lý theo hướng khác** | Network Inspector giữ toàn bộ response | 200 response × 200 KB: RSS +136,5 MB. Với lịch sử không giới hạn và giao diện cũ: mở request có body 200 KB, frame 113,6 ms; gõ tìm kiếm trong 5.000 request, 9 frame giật, UI bị chặn tới 206 ms | Theo quyết định của người dùng, lịch sử **vẫn không giới hạn** (mặc định). Thay vào đó, danh sách, tìm kiếm và màn hình chi tiết được tải lười (mục 4). Bộ nhớ vẫn tăng theo số response được giữ: 400 × 200 KB làm RSS tăng 338 MB |
| 6 | Thấp | Chưa sửa | Panel Route Tracker chậm khi lịch sử dài | 608 mục: frame 123 ms, UI đứng 251 ms | `iac_route_tracker_widget.dart`: toàn bộ lịch sử được render trong `Column`; `_routeHistory` của observer không giới hạn |
| 7 | Thấp | Chưa sửa | Console đang mở khi log đến dồn dập | 2.000 log trong 0,7 s: 23,9 fps, frame tối đa 62,5 ms, UI bị chặn 20,1% | `setState` theo từng log và lọc lại toàn bộ danh sách mỗi frame |

## 4. Các bản sửa

| Lỗi | Tệp | Cách sửa | Kiểm thử |
|---|---|---|---|
| Hiệu năng #1 | `lib/src/ui/in_app_console_screen.dart` | `CustomScrollView` với hai `SliverList` và `center`. Log có sẵn khi mở được dựng từ dưới lên, mới nhất trước; log mới được dựng tiếp phía dưới. Khi log không vừa màn hình, danh sách neo ở đáy (`anchor: 1.0`) nên chỉ dựng các log đang hiện. Khi log vừa màn hình, vẫn hiện từ trên xuống như cũ | `test/in_app_console_screen_test.dart` |
| Hiệu năng #2 | `iac_performance_service.dart`, `iac_performance_overlay_extension.dart` | Service chỉ đo khi stream có listener (overlay hiện hoặc panel mở). `onInit` không còn gọi `start()`. `captureData()` dùng `sample()`: lấy mẫu mới khoảng 1 s nếu không đang đo. Thêm `isRunning`. Vòng lặp frame chỉ có một callback chờ. Lỗi platform channel trả về 0 | `iac_performance_capture_data_test.dart` |
| Chức năng #1 | `iac_statistics_extension.dart` | Mọi thao tác file đi qua một hàng đợi tuần tự. Các log đến cùng lúc được gộp vào một lần ghi. File được viết lại từ 500 log trong bộ nhớ khi đạt 1.000 dòng. Bộ nhớ giữ tối đa 500 log. Đường dẫn file được cache | `iac_statistics_persistence_test.dart` |
| Chức năng #2 | Export Logs, Network Inspector, Performance Overlay, Log Statistics, tài liệu core | **Export Logs:** `_extensionContext` không còn `final`. **Network Inspector:** `onDispose` chỉ gỡ interceptor và giữ danh sách Dio; `onInit` gắn lại (không gắn trùng). **Performance Overlay:** `onDispose` chỉ ẩn overlay; `service` và `overlayVisible` được giữ vì app vẫn dùng. **Log Statistics:** không đóng `_controller`; file được đọc một lần (future dùng chung); khi đăng ký lại chỉ ghi nhận log phát sinh trong lúc bị gỡ (tìm theo log cuối đã ghi nhận). **Core:** tài liệu `onInit`/`onDispose` nói rõ extension có thể được đăng ký lại | 4 tệp `*_lifecycle_test.dart` |
| Chức năng #3 | Device Info, Route Tracker, Performance Overlay, Log Statistics, Network Inspector | `Expanded`/`Flexible`/`Wrap` ở 8 vị trí. Nhãn và giá trị dài được rút gọn (ellipsis) hoặc xuống dòng | 5 tệp test cỡ chữ 2.0 |
| Hiệu năng #3 | `iac_statistics_extension.dart` | Panel tính lại thống kê ngay ở thay đổi đầu tiên, sau đó tối đa mỗi 500 ms khi log đến liên tục; thay đổi cuối luôn được hiển thị. Kết quả được lưu sẵn (`_PanelStats`), nên `build` không tính lại. Xoá lịch sử được hiển thị ngay | `iac_statistics_panel_test.dart` |
| Hiệu năng #5 | `iac_network_inspector_ext.dart`, `iac_network_inspector_extension.dart`, `iac_network_inspector_screen.dart`, `iac_network_detail_screen.dart` | **Lịch sử:** không giới hạn theo mặc định; tuỳ chọn `IacNetworkInspectorExt(maxHistory: ...)`. **Danh sách:** màn hình tự giữ danh sách và thêm dần theo từng request mới (không chép và lọc lại toàn bộ mỗi lần dựng lại); URL được chuyển sang chữ thường một lần; danh sách Tag/Method cập nhật dần, sửa lỗi bộ lọc thiếu tag/method của request mới. **Tìm kiếm:** chờ 200 ms sau phím cuối; khi gõ thêm ký tự chỉ lọc trên kết quả hiện có. **Chi tiết:** body được định dạng một lần, trên isolate khác khi có thể lớn; vẽ theo từng dòng (`SliverList`), dòng dài hơn 2.000 ký tự được chia nhỏ; thêm nút Copy body; `SelectionArea` thay cho `SelectableRegion` tạo `FocusNode` mỗi lần dựng lại | `iac_network_inspector_screen_test.dart`, `iac_network_inspector_lifecycle_test.dart` |

CHANGELOG được ghi vào các phiên bản chưa phát hành: `in_app_console` 4.0.0; `iac_statistics_ext`, `iac_network_inspector_ext`, `iac_export_logs_ext`, `iac_device_info_ext`, `iac_route_tracker_ext` 3.0.0; `iac_performance_overlay_ext` 2.0.0 (số ban đầu là 3.2.0, 2.1.2 và 1.1.2, xem cuối mục 4). README của Performance Overlay và Network Inspector đã cập nhật.

**Thay đổi hành vi:**

- **Snapshot:** `capture()` mất khoảng 1 s khi overlay ẩn và panel đóng, vì Performance Overlay đo một lượt mới.
- **Performance Overlay:** gỡ extension sẽ ẩn overlay; đăng ký lại thì khôi phục lựa chọn đã lưu.
- **Panel Log Statistics:** cập nhật tối đa mỗi 500 ms khi log đến liên tục.
- **Network Inspector:** danh sách chỉ lọc khi ngừng gõ 200 ms.

**Thay đổi khác (2026-12-27): bắt `print` và `debugPrint` trong app `example/`**

- `example/lib/main.dart`: `main()` chạy app trong một `Zone` có thay thế hàm `print`. Mỗi dòng được ghi vào console qua logger nhãn `Print` (`MicroFrontendApp.printLogger`) và vẫn in ra IDE. `debugPrint` mặc định cũng in qua `print` nên được bắt theo. `ensureInitialized` và `runApp` nằm trong cùng zone. Thêm thẻ "Print Capture" trên màn hình chính với hai nút `print()` và `debugPrint()`. Core và các extension không thay đổi.
- Kiểm chứng trên iPhone 18 Pro Simulator (`flutter run`, debug), đọc lịch sử console qua VM service:
  - Có dòng `[RouteTracker] didPush: /` (do `debugPrint` của Route Tracker in ra khi khởi động).
  - Có hai dòng `print()` và `debugPrint()` gọi từ một frame callback, cùng zone với các callback cử chỉ.
  - Mỗi dòng xuất hiện một lần trong console, mang nhãn `Print`, và vẫn xuất hiện trong output của `flutter run`.
- Kiểm thử E2E chạm nút (2026-12-27), không cần thao tác tay:
  - Cách làm: một script nối vào VM service, cuộn nút vào màn hình và lấy toạ độ tâm nút. Sau đó gửi gói `PointerData` (add/down, rồi up/remove) qua hook của engine `_invoke1(onPointerDataPacket, _onPointerDataPacketZone, …)`, tức đường mà một lần chạm thật đi qua, chạy trong zone app đã đăng ký.
  - **Đạt 3/3:**
    - chạm `print()` thêm đúng một log `print() called at …` nhãn `Print`;
    - chạm `debugPrint()` thêm đúng một log `debugPrint() called at …` nhãn `Print`;
    - log `[RouteTracker] didPush: /` lúc khởi động có trong console.
  - Cả hai dòng vẫn được in ra output của `flutter run`.
- Không ảnh hưởng tới kiểm thử tích hợp, vì harness gọi `MicroFrontendApp.initialize()` và `pumpWidget(MyApp())` chứ không gọi `main()`.
- `log()` của `dart:developer` không bắt được theo cách này.

**Thay đổi khác (2026-12-27): đánh lại số phiên bản**

- **Lý do:** `in_app_console` 3.2.0 có breaking change. Lớp dùng `implements` với `InAppConsoleExtension` hoặc `InAppConsoleExtensionContext` phải có thêm `captureData()` hoặc `extensions`. `iac_network_inspector_ext` 2.1.1 (đã phát hành) thuộc trường hợp này và không biên dịch được với core 3.2.0.
- **Số mới:** `in_app_console` 4.0.0; `iac_performance_overlay_ext` 2.0.0; `iac_snapshot_ext` giữ 1.0.0 (chưa phát hành); 5 extension còn lại 3.0.0. Mọi extension yêu cầu `in_app_console: ^4.0.0`. Mã nguồn chỉ đổi chuỗi `version`.
- **Kiểm chứng nâng cấp** (app giả lập dùng core 3.1.1 và Network Inspector 2.1.1, máy chủ pub giả lập):

| Cách nâng cấp | Đánh số cũ (3.2.0 / 2.1.2) | Đánh số mới (4.0.0 / 3.0.0) |
|---|---|---|
| `flutter pub upgrade` | Chạy được, lên bản mới | Chạy được, giữ bản cũ |
| `flutter pub upgrade in_app_console` | **Lỗi biên dịch** | Chạy được, giữ bản cũ |
| Chỉ sửa ràng buộc của core rồi `flutter pub get` | **Lỗi biên dịch** | Pub từ chối và gợi ý nâng `iac_network_inspector_ext` lên `^3.0.0` |
| `flutter pub upgrade --major-versions` | Không đo | Chạy được, lên bản mới |

- **Công cụ:** thêm `scripts/check_breaking_change.sh`, so với bản trên pub.dev và phân tích các extension đã phát hành với core hiện tại. Script báo lỗi với cách đánh số cũ và đạt với cách đánh số mới. Lệnh `/check_version_consistent` chạy thêm script này.
- **Kiểm thử:** kết quả các bộ test giống hệt `main`. Core, Device Info, Snapshot, Log Statistics đạt toàn bộ; 5 bộ có lỗi sẵn trên `main`: Performance Overlay (3), Route Tracker (2), Network Inspector (1), Export Logs (1), `example` (1).

## 5. Kết quả sau khi sửa

### 5.1. So sánh trước và sau

| Chỉ số | Trước | Sau |
|---|---|---|
| Mở console với 10.000 log: frame dài nhất | 8.025,8 ms | 52,3 ms |
| Mở console với 10.000 log: UI đứng lâu nhất | 9.989,7 ms | 55,5 ms |
| Mở console với 10.000 log: ΔRSS | +475,6 MB | +17,2 MB (lần đo sau đợt sửa mức cao; lần đo gần nhất ΔRSS âm do GC) |
| Gõ tìm kiếm trong 10.000 log của console: frame dài nhất | 768,8 ms | 28,8 ms |
| App không làm gì, overlay ẩn: FPS | 66,6 | 0,3 |
| App không làm gì, overlay ẩn: CPU | 1,8% | 0,4% |
| `pumpAndSettle` khi overlay ẩn | Không dừng | Dừng |
| F6, sau 1.200 log: dòng trong file | 61 (36 dòng hỏng) | 699 (0 dòng hỏng) |
| F6: log bị mất / đúng thứ tự / `total` | 490 / không / 1.200 | 0 / có / 500 |
| F7: extension lỗi khi đăng ký lại | 4/7 | 0/7 |
| F3, F4 ở cỡ chữ 2.0: vị trí tràn | 5 | 0 |
| P4b, panel Log Statistics mở, 600 lỗi: frame giật | 20/31 | 1/41 |
| P4b: build p50 / p90 | 21,7 / 48,5 ms | 4,5 / 5,9 ms |
| P4b: UI bị chặn | 44,1% | 11,1% |
| P9c, mở request có body 200 KB: frame dài nhất | 113,6 ms | 52,2 ms |
| P9c: UI đứng lâu nhất | 121,6 ms | 59,9 ms |
| P9c: ΔRSS | +91,1 MB | +23,9 MB |
| P10c, gõ tìm kiếm trong 5.000 request: frame giật | 9 | 3 |
| P10c: UI bị chặn | 18,6% | 13,9% |
| P10c: mỗi phím, từ phím thứ 2 | – | 15–19 ms, không có khoảng dừng |
| P10d, cuộn 5.000 request | 61,9 fps | 63,3 fps |

**Khoảng dừng còn lại khi tìm kiếm (P10c):**

- **Phím đầu tiên khựng khoảng 200–330 ms**, do ô tìm kiếm nhận focus và bàn phím khởi tạo. Đo riêng từng phím cho thấy việc lọc không gây dừng.
- **Mở danh sách Network Inspector mất khoảng 100 ms** (P9b, P10b), như nhau với 400 hay 5.000 request và như trước khi sửa. Đây là chi phí mở màn hình, không phụ thuộc lịch sử.

Mốc "Trước" của P9c/P10 là lần đo với lịch sử không giới hạn và giao diện cũ (400 response 200 KB; 5.000 request).

### 5.2. Số liệu hiện tại (P1–P10)

P1–P8 đo sau đợt sửa lỗi mức trung bình. P9–P10 đo sau khi đổi giao diện Network Inspector (lịch sử không giới hạn).

| ID | Kịch bản | Frame | FPS | Frame giật | Build p50 / p90 / max (ms) | UI stall max (ms) | UI bị chặn | ΔRSS (MB) |
|---|---|---|---|---|---|---|---|---|
| P1a | Idle, overlay ẩn, console đóng (không đo; CPU 0,4%) | 1 | 0,3 | 0 | 1,1 / 1,1 / 1,1 | 7,7 | 0% | 0,3 |
| P1b | Idle, overlay hiện (đang đo; CPU 1,7%) | 194 | 64,6 | 0 | 0,7 / 0,8 / 7,1 | 13,0 | 0% | 21,0 |
| P2a | 2.000 log, console đóng | 2 | 2,8 | 0 | 0,7 / 0,7 / 0,7 | 11,9 | 0% | 9,8 |
| P2b | Ghi file Log Statistics sau đợt log (file 950 dòng) | 0 | 0 | 0 | – | 16,6 | 0% | 0,1 |
| P3 | 2.000 log, console đang mở | 47 | 34,0 | 1 | 5,4 / 10,5 / 74,1 | 81,6 | 7,9% | 50,0 |
| P4a | 600 lỗi khác nhau, console đóng | 2 | 3,6 | 0 | 0,9 / 0,9 / 0,9 | 7,2 | 0% | 6,5 |
| P4b | 600 lỗi khác nhau, panel Log Statistics mở | 41 | 35,7 | 1 | 4,5 / 5,9 / 26,7 | 62,2 | 11,1% | – |
| P4c | Đổi nhóm Pattern → TF-IDF (500 lỗi) | 103 | 43,6 | 0 | 0,5 / 0,7 / 8,7 | 39,7 | 2,1% | 9,3 |
| P5 | 2.000 log, đã gỡ Log Statistics | 2 | 2,8 | 0 | 0,7 / 0,7 / 0,7 | 11,4 | 0% | – |
| P6a | Ghi 10.000 log | 2 | 2,2 | 0 | 0,6 / 0,6 / 0,6 | 22,7 | 2,1% | 3,6 |
| P6b | Mở console với 10.000 log | 53 | 55,0 | 2 | 0,6 / 2,2 / 52,3 | 55,5 | 7,9% | – |
| P6c | Fling danh sách 4 lần (10.000 log) | 387 | 61,5 | 0 | 2,1 / 4,2 / 9,5 | 19,8 | 0,3% | 36,8 |
| P6d | Gõ "timeout" để tìm (10.000 log) | 132 | 63,8 | 7 | 0,7 / 1,7 / 28,8 | 37,1 | 9,0% | – |
| P7a | `capture()` với 10.000 log (1.010 ms) | 73 | 69,7 | 0 | 0,5 / 0,6 / 0,7 | 8,6 | 0% | – |
| P7b | Mở chi tiết snapshot | 98 | 51,6 | 1 | 0,6 / 2,1 / 31,2 | 36,9 | 1,7% | – |
| P7c | Copy JSON snapshot | 63 | 43,5 | 0 | 0,5 / 0,9 / 4,4 | 90,8 | 6,0% | 16,2 |
| P8a | Mở panel Route Tracker (8 mục) | 169 | 58,6 | 0 | 0,9 / 2,5 / 13,0 | 18,1 | 0,5% | 8,6 |
| P8b | Mở panel Route Tracker (608 mục) | 157 | 50,4 | 1 | 0,3 / 0,5 / 118,3 | 238,6 | 8,2% | 30,1 |
| P9a | 400 request, response 200 KB (giữ đủ 400) | 3 | 0,7 | 0 | 1,2 / 1,2 / 1,2 | 11,2 | 0% | 338,2 |
| P9b | Mở danh sách Network Inspector (400 request) | 190 | 56,7 | 1 | 0,6 / 5,5 / 100,3 | 144,1 | 4,7% | 41,6 |
| P9c | Mở và cuộn request có body 200 KB | 257 | 62,5 | 1 | 0,7 / 2,9 / 52,2 | 59,9 | 2,9% | 23,9 |
| P10b | Mở danh sách Network Inspector (5.000 request) | 78 | 46,9 | 1 | 0,6 / 0,8 / 99,8 | 146,1 | 8,5% | 15,7 |
| P10c | Gõ "orders/49" để tìm (5.000 request) | 157 | 56,2 | 3 | 0,9 / 2,0 / 26,6 | 193,4 | 13,9% | 54,6 |
| P10d | Fling danh sách 4 lần (5.000 request) | 398 | 63,3 | 0 | 0,9 / 6,0 / 8,7 | 15,3 | 0% | 34,4 |

Ghi chú:

- **P1c:** `pumpAndSettle` dừng được khi overlay ẩn; việc đo dừng sau khi ẩn overlay.
- **P9d:** RSS 989 MB trước khi gọi `clearHistory()` / `clearLogs()`, 693 MB sau đó.
- **P10a:** giữ đủ 5.000 request.

## 6. Số liệu ban đầu, trước khi sửa (P1–P9)

| ID | Kịch bản | Frame | FPS | Frame giật | Build p50 / p90 / max (ms) | UI stall max (ms) | UI bị chặn | ΔRSS (MB) |
|---|---|---|---|---|---|---|---|---|
| P1a | Idle, overlay ẩn, console đóng | 200 | 66,6 | 0 | 0,6 / 0,8 / 1,0 | 8,5 | 0% | 15,1 |
| P1b | Idle, đã dừng vòng lặp frame của Performance Overlay | 1 | 0,3 | 0 | 1,1 / 1,1 / 1,1 | 6,0 | 0% | 0,6 |
| P2a | 2.000 log, console đóng | 2 | 2,9 | 0 | 0,7 / 0,7 / 0,7 | 14,8 | 0% | 5,8 |
| P2b | Ghi file Log Statistics sau đợt log (file còn 101 dòng) | 0 | 0 | 0 | – | 5,9 | 0% | 0 |
| P3 | 2.000 log, console đang mở | 35 | 23,9 | 1 | 7,3 / 13,8 / 62,5 | 75,8 | 20,1% | 51,5 |
| P4a | 600 lỗi khác nhau, console đóng | 2 | 3,8 | 0 | 0,3 / 0,3 / 0,3 | 6,9 | 0% | 7,0 |
| P4b | 600 lỗi khác nhau, panel Log Statistics mở | 31 | 19,2 | 20 | 21,7 / 48,5 / 53,6 | 58,5 | 44,1% | 47,5 |
| P4c | Đổi nhóm Pattern → TF-IDF (500 lỗi) | 103 | 43,0 | 1 | 0,3 / 0,3 / 63,9 | 65,6 | 2,6% | – |
| P5 | 2.000 log, đã gỡ Log Statistics | 2 | 2,8 | 0 | 0,3 / 0,3 / 0,3 | 9,4 | 0% | – |
| P6a | Ghi 10.000 log | 2 | 2,3 | 0 | 0,6 / 0,6 / 0,6 | 21,8 | 2,0% | 5,5 |
| P6b | Mở console với 10.000 log | 5 | 0,5 | 2 | 8,3 / 8.025,8 / 8.025,8 | 9.989,7 | 92,1% | 475,6 |
| P6c | Fling danh sách 4 lần (10.000 log) | 385 | 60,6 | 1 | 1,6 / 3,1 / 27,8 | 40,3 | 1,3% | – |
| P6d | Gõ "timeout" để tìm (10.000 log) | 133 | 46,4 | 5 | 0,7 / 1,8 / 768,8 | 845,7 | 33,9% | – |
| P7a | `capture()` với 10.000 log (6 ms) | 1 | – | 0 | 0,3 / 0,3 / 0,3 | 0 | 0% | 1,4 |
| P7b | Mở chi tiết snapshot | 97 | 51,1 | 1 | 0,5 / 1,3 / 30,7 | 35,8 | 1,7% | – |
| P7c | Copy JSON snapshot | 64 | 43,2 | 0 | 0,2 / 0,6 / 5,4 | 120,4 | 7,9% | 4,6 |
| P8a | Mở panel Route Tracker (8 mục) | 171 | 59,3 | 1 | 1,0 / 1,3 / 20,6 | 25,9 | 0,8% | – |
| P8b | Mở panel Route Tracker (608 mục) | 154 | 48,6 | 1 | 0,2 / 0,3 / 123,4 | 251,1 | 10,0% | 18,6 |
| P9a | 200 request, response 200 KB | 3 | 1,3 | 0 | 0,3 / 0,7 / 0,7 | 9,4 | 0% | 136,5 |
| P9b | Mở danh sách Network Inspector (200 request) | 188 | 56,1 | 1 | 0,6 / 5,0 / 85,0 | 95,5 | 3,5% | 16,9 |
| P9c | Mở và cuộn request có body 200 KB | 260 | 62,4 | 2 | 0,5 / 8,7 / 105,1 | 111,2 | 4,0% | 69,0 |

Ghi chú:

- **P1c (ban đầu):** `pumpAndSettle` không dừng khi vòng lặp frame của Performance Overlay đang chạy.
- **P9d (ban đầu):** RSS 1.302 MB trước khi gọi `clearHistory()` / `clearLogs()`, 1.165 MB sau đó.
- **ΔRSS âm (ghi "–"):** do GC giải phóng bộ nhớ của kịch bản trước, không phản ánh chi phí của kịch bản đang đo.
- **RSS (Resident Set Size):** bộ nhớ RAM vật lý mà tiến trình app đang chiếm, gồm heap Dart, engine, ảnh và thư viện; ΔRSS là phần tăng thêm trong kịch bản.
- **Thời điểm chạy:** bộ chức năng ban đầu chạy trên một simulator tạm (đã xoá). Các lần chạy sau dùng simulator iPhone 18 Pro có sẵn.
