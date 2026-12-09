# Đối chiếu canvas thiết kế ↔ Flutter (e23bde1)

Canvas: claude.ai/artifact/SLpaB9m3dCNVgUPcXaUeZV (`project/*.dc.html`, bản 1796825439-1fe5, chỉ đọc).
Cột "Sửa" = đã sửa trong lượt này (chưa commit). "Để lại" = không sửa, lý do ở cột Ghi chú.

## Chung (token, shell)

| Mục | Thiết kế | Code trước | Trạng thái | Ghi chú |
|---|---|---|---|---|
| Màu chữ tối | chính .88, phụ .72, mờ .58 | .85 / .65 / .45 | Sửa | `AppColors.dark` |
| Font | Be Vietnam Pro + JetBrains Mono | font hệ thống | Sửa (lượt 3) | `assets/fonts` (Be Vietnam Pro 400–700 từ google/fonts, JetBrains Mono 400/500 từ JetBrains/JetBrainsMono, ~1,1 MB), giấy phép OFL đăng ký ở trang giấy phép; theme nút/ô nhập/snackbar đặt font rõ vì `textStyle` của nút không thừa hưởng font của theme |
| Thanh tab | 5 hub, nền #0A0A17, nhãn 10.5 | khớp | — | |
| Tiêu đề hub | "+ Tạo" / "+ Lịch trình" ở góc phải header | chấm kết nối; nút tạo là FAB trong từng màn | Sửa | `HubScaffold` nhận nút tạo của màn đang hiện; FAB chỉ còn khi màn mở riêng |
| Chọn mục Tự động | chip ngang | segmented | Sửa | `HubScaffold(chips: true)` |

## Trang chủ (Main)

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Dòng phụ header | "MacBook Pro · qua relay" | "Đã kết nối qua relay" | Sửa → "SenClaw · qua relay" (daemon không trả tên máy) |
| "Hôm nay" | lịch + lịch trình, pill "Lịch"/"Lịch trình" | chỉ sự kiện lịch, không pill | Sửa: thêm lịch trình có lần chạy tới hôm nay + pill |
| Thẻ đang chạy | thanh tiến độ 3/5 + dòng việc đang làm | chỉ "Đang làm việc…" | Để lại: relay không có todo/progress của phiên |
| Ô hỏi, Cần bạn, Tất cả phiên | | khớp | — |

## Chat

| Mục | Thiết kế | Code | Trạng thái |
|---|---|---|---|
| Header (phiên · agent · model ▾, workbench, +) | | khớp; nút workbench chỉ hiện khi đã có artifact | Để lại (cố ý: không có endpoint liệt kê) |
| Dải todo "Chạy lại test… 3/5" dưới header | có | không | Để lại: không có dữ liệu todo trên relay |
| Bong bóng, thẻ xin quyền, ô nhập bo 22, nút gửi tròn | | khớp | — |

## Phiên (Sessions)

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Chip | Tất cả N · Đang chạy N · Chat · Code · Cowork | Tất cả · Chat · Code | Sửa: thêm "Đang chạy N" (agent states). Cowork: để lại (không phân loại được từ SessionInfo) |
| Cột phải | giờ mono + chấm xanh khi đang chạy | giờ thường | Sửa |
| Tên phiên chọn | màu chữ thường, nền nhấn | chữ màu nhấn | Sửa |
| Pill "chờ bạn" | có | không | Sửa (lượt 2): chat ghi jid phiên vào PendingInteraction; pill hiện khi phiên còn yêu cầu chờ |

## Ghép nối (Pairing / Welcome)

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Logo | 64, bo 16 | 72, bo 18 | Sửa |
| Khung QR 250×250 (góc, vạch quét) | có | không | Sửa |
| "Dán liên kết kết nối" | nút phụ | không | Sửa: đọc clipboard, kiểm `senclaw://`/`semaclaw://`, dùng chung luồng verify với màn quét |
| Bước 1/2: in đậm "Kênh → Ứng dụng di động", mono `semaclaw://` | | chữ thường | Sửa |
| Bộ chọn ngôn ngữ / Hub URL | không có | có | Để lại (cần thiết khi chưa ghép) |

## Space

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Ứng dụng | lưới 4 cột, ô 60 bo 16, nhóm "Đang chạy"/"Đã cài", ô "+ Thêm" | danh sách ListTile | Sửa: lưới; nhóm theo `enabled`; menu khi nhấn giữ |
| Ghi chú | thẻ surface + giờ mono | Card surfaceAlt | Sửa màu thẻ + giờ cập nhật |
| Lịch | dải 7 ngày + thẻ sự kiện | table_calendar, mở ở dạng tháng; tab Danh sách đứng trước | Sửa (lượt 2): mở ở chế độ tuần, "Theo ngày" đứng trước, chọn bằng segmented; tháng/2 tuần vẫn đổi được |
| Wiki | cây thư mục | khớp | — |

## Tự động

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Hàng số liệu (Đang chạy / Hôm nay / Lỗi) | có | không | Sửa → Đang bật / Tạm dừng / Lỗi (từ `status`, `last_status`) |
| Thẻ lịch trình | tên, mô tả lịch + lần tới, công tắc, pill lần trước, "Chạy ngay"/"Thử lại" | ListTile + nút huỷ | Sửa: công tắc = `PATCH status active/paused`, nút = `POST …/run-now`, xoá vào menu |
| Tạo lịch trình | | gửi `cron` — daemon đọc `cron_advanced` | Sửa: gửi thêm `cron_advanced` |
| Mục "Đang chạy" (tiến độ bước) | có | không | Để lại: không có tiến độ run trên API lịch trình |
| Số trên chip (Lịch trình 5…) | có | không | Sửa (lượt 2): `HubSegment.count` tải 1 lần khi mở hub — lịch trình, workflow, tác vụ nền; Điều phối không có số |

## Phiên code (Code)

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Header: tên + nhánh mono | | tên + workspace cỡ 10 | Sửa: workspace mono 11.5 |
| Mục | segmented Hội thoại · Thay đổi N · Terminal | TabBar Chat · Files · Git | Sửa kiểu → segmented Hội thoại · Tệp · Git |
| Diff + "Duyệt và commit", Terminal, chế độ "Tự động ▾" | có | không | Để lại: `CodeApi` không có diff/commit/terminal |

## Thêm (More)

| Mục | Thiết kế | Code trước | Trạng thái |
|---|---|---|---|
| Thẻ kết nối | tên máy · "Đã kết nối · daemon 0.2.16" | "SenClaw · N profile" | Sửa: version từ `GET /api/system/version` |
| Ngôn ngữ | giá trị + › | segmented | Sửa: hàng giá trị, chọn trong sheet |
| Đồng bộ định kỳ | "15 phút ›" một hàng | công tắc + chip chu kỳ | Sửa: một hàng, sheet có "Tắt" + các chu kỳ |
| Giá trị phụ (1 chờ review, 2 nhóm, 18, token/7 ngày) | có | không | Sửa (lượt 2): "N đang mở" (phiên code — không có trạng thái review), số nhóm cowork, số skill, token 7 ngày; request hỏng thì hàng để trống |
| Chân trang "SenClaw Connect 1.2.0" | có | không | Để lại: chưa có package_info; không muốn hardcode lệch pubspec |

## Câu hỏi còn mở
- Màn Code "Thay đổi / Terminal / Duyệt và commit" cần endpoint daemon — có trong kế hoạch không?

## Ghi chú kỹ thuật
- Luồng verify ghép nối chuyển sang `lib/services/pairing_link.dart` (màn quét + nút dán dùng chung). Bỏ luôn các `debugPrint` in key/token khi quét.
- `flutter analyze` tự thêm `analyzer.exclude` vào `analysis_options.yaml`; đã trả file về như cũ.
- `pubspec.lock`: `flutter pub get` nâng matcher/meta/test_api/vector_math theo SDK Flutter đang cài (lock cũ không khớp SDK, không do font).
- Kiểm tra: `flutter analyze` sạch, `flutter test` 69/69. Chưa chạy trên máy thật/simulator.
- `compactCount` chuyển từ màn Mức dùng sang `lib/util/format.dart` để mục Thêm dùng chung.
