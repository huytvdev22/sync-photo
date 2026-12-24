# Lịch sử phát hành SyncPhoto

## v1.3.0 (2026-12-24)

### Tính năng mới & Cải tiến
* **Gộp hoàn toàn trình quay vào Cửa sổ chính (`Quay màn hình`):**
  * Xoá hẳn popup quay rời cũ và nút *Tách cửa sổ mini*; mọi thao tác mở quay (từ Popover, Menu Bar, tab *Đồng bộ*) đều mở thẳng Cửa sổ chính ở tab **`Quay màn hình`** (đổi tên từ *Quay FaceTime*).
  * Khắc phục lỗi dừng quay xong nhưng đồng hồ vẫn giữ thời gian cũ — tự động reset về `00:00` và làm sạch trạng thái meter/cửa sổ.
* **Tìm kiếm cửa sổ & lưu cấu hình màn hình quay (Preset):**
  * Thêm ô tìm kiếm (`NSSearchField`) lọc realtime cửa sổ đang mở theo tên app, bundle ID hoặc tiêu đề (FaceTime, Zalo, Meet...).
  * Lưu/quản lý danh sách cấu hình màn hình quay ngay trong `state.json` (schema v4, tương thích ngược bản cũ và tạo sẵn preset mặc định cho **FaceTime**).
  * Mỗi preset hỗ trợ: tên gợi nhớ, App (`bundleIdentifier`/`appName`), từ khoá tiêu đề tuỳ chọn, tuỳ chọn **Chỉ gợi ý khi App mở ≥ 2 cửa sổ** (tránh gợi ý nhầm cửa sổ chat Zalo / màn hình chờ FaceTime) và bật/tắt gợi ý nhanh.
* **Tự động dừng khi kết thúc cuộc gọi:**
  * **Mặc định bật:** tự động dừng và lưu MP4 khi cửa sổ đang quay bị đóng/biến mất.
  * **Tuỳ chọn thêm (mặc định tắt):** tự động dừng khi im lặng cả 2 chiều (Loa App & Mic) quá X giây (mặc định `20s`), hỗ trợ chỉnh các mức `10s / 15s / 20s / 30s / 45s / 60s / 120s`, lưu vào `state.json` và hiển thị rõ lý do tự dừng trên thanh trạng thái & nhật ký.
* **Gợi ý quay nhanh nhẹ trên Menu Bar:**
  * Dùng `WindowWatcherService` (`CGWindowListCopyWindowInfo`) chỉ quét khi không đang quay và có ít nhất 1 app trong danh sách preset đang chạy.
  * Khi khớp cấu hình có bật gợi ý: đổi nhãn icon Menu Bar thành **`● Quay <Tên>?`**, hiện banner đầu Popover gồm 3 nút **`● Quay ngay`**, **`Tuỳ chỉnh`**, **`Bỏ qua`**, và thêm mục **`● Quay ngay`** trong menu chuột phải icon Menu Bar.

## v1.2.0 (2026-12-22)

### Tính năng mới
* **Cửa sổ chính 2 cột tối giản (phong cách Cloudflare WARP):**
  * Chạy song song cùng **Menu Bar Popover** hiện tại: Popover dành cho thao tác đồng bộ siêu nhanh, còn Cửa sổ chính dùng để duyệt ảnh lớn, quay FaceTime, quản lý tệp và cài đặt. Bấm nút mở rộng (`⤢`) trên Popover, chuột phải icon Menu Bar → *Mở cửa sổ chính SyncPhoto*, hoặc nhấn **`Cmd + 1`** / **`Cmd + ,`**.
  * Thiết kế nền tối sâu (`#111111`), titlebar trong suốt, Sidebar trái thu gọn mượt mà (`208pt` ↔ `68pt`), điểm nhấn màu cam ấm (`#F6821F`) và tùy chọn chuyển đổi sang giao diện theo hệ thống macOS.
  * Tự hiện icon trên Dock khi cửa sổ chính đang mở để tiện `Cmd + Tab`, và tự thu về Menu Bar khi đóng cửa sổ.
* **6 tab mạch lạc trong Sidebar:**
  * **Đồng bộ:** Tự động chuyển giữa giao diện Hero tối giản (khi hết ảnh hoặc thiếu quyền Photos) kèm dropdown phạm vi quét và **lưới thumbnail lớn (`NSCollectionView`)** có badge `LIVE`/`REC`/`VIDEO`/`ẢNH` khi có mục chờ gửi.
  * **Quay FaceTime:** Nhúng trình chọn cửa sổ, preview thời gian thực, thanh trượt âm lượng App/Mic & meter ngay trong cửa sổ chính, kèm nút **`Tách cửa sổ mini`** nổi gọn (`NSFloatingWindowLevel`) khi đang gọi.
  * **Thư viện & Tệp:** Xem/khôi phục/gửi lại ảnh đã bỏ qua và quản lý toàn bộ video trong `Recordings/` (hiển thị dung lượng, phát nhanh, xoá từng file hoặc dọn hàng loạt video đã sync).
  * **Chẩn đoán:** Kiểm tra trực quan trạng thái 3 quyền macOS (*Photos*, *Screen Recording*, *Microphone*), thống kê dữ liệu lưu trữ `state.json` và xem/sao chép nhật ký sự kiện gần đây (`SyncLogStore`).
  * **Cài đặt:** Tách riêng toàn bộ bộ lọc ảnh, mốc quét, mặc định quay màn hình, khởi động cùng macOS và chế độ giao diện bằng các công tắc trực quan.
  * **Thông tin:** Hiển thị phiên bản, tóm tắt điểm mới và lối tắt mở thư mục dữ liệu/Recordings.

## v1.1.1 (2026-12-04)

### Tính năng & Sửa lỗi
* **Hỗ trợ quay video Dọc & Tự động theo chiều cửa sổ:**
  * Thêm 4 chế độ khung hình: *Tự động theo cửa sổ (720p / 1080p)*, *Cố định Ngang 16:9 (1280x720)*, và *Cố định Dọc 9:16 (720x1280)*. Khi cửa sổ FaceTime ở dạng dọc (gọi từ iPhone), video tự động xuất đúng khung dọc không bị viền đen hai bên.
  * Khung Mini Preview giữ đúng tỷ lệ dọc/ngang và hiển thị kích thước xuất dự kiến ngay trên thanh trạng thái.
* **Đồng bộ trạng thái Menu Bar & cửa sổ Quay:** Đọc trực tiếp từ một nguồn trạng thái duy nhất qua `NSNotificationCenter` (`SyncPhotoRecorderDidUpdateNotification` / `DidFinishNotification`), khắc phục triệt để tình trạng cửa sổ đã dừng nhưng Menu Bar vẫn hiển thị đang quay.
* **Chống treo khi dừng quay & thoát app:**
  * Đưa thao tác dừng `AVCaptureSession` sang queue nền để không block Main Thread, thêm timeout an toàn cho `stopCapture` và `finishWriting`.
  * Chuyển đọc thời lượng video `AVURLAsset.duration` sang bất đồng bộ (không đơ UI nếu có file MP4 ghi dở).
  * Bổ sung phím tắt **`Cmd + Q`** (Main Menu) và `forceStopForTermination` để thoát nhanh gọn từ mọi cửa sổ/Popover.

## v1.1.0 (2026-12-04)

### Tính năng mới
* **Quay cửa sổ FaceTime kèm ghi âm 2 chiều:**
  * Hỗ trợ quay riêng cửa sổ FaceTime (hoặc bất kỳ cửa sổ nào để test) bằng `ScreenCaptureKit`, tự co giãn giữ đúng tỷ lệ (`720p` / `1080p`) khi kéo to/nhỏ cửa sổ giữa cuộc gọi mà không làm gãy video.
  * Thu đồng thời âm thanh hệ thống cấp Display (bắt trọn âm thanh từ tiến trình nền của FaceTime/trình duyệt) và Microphone qua `AVCaptureSession`, trộn thành 1 track AAC duy nhất tương thích iPhone Photos & Google Photos.
  * Cửa sổ Mini Preview xem trước cửa sổ sắp quay, chọn thiết bị Microphone (ưu tiên MacBook Microphone để không ép AirPods chuyển sang Hands-Free), và 2 thanh trượt chỉnh **Âm lượng App / Âm lượng Mic (`0% – 200%`)** theo thời gian thực (tắt sẵn Auto-Ducking mặc định).
* **Xem lại video & thao tác nhanh từ Menu Bar:**
  * Thêm nút **`Mở video vừa quay`** và **`Thư mục lưu`** ngay trên cửa sổ Quay.
  * Thêm nút **`▶`** trên từng dòng `REC` trong Popover để mở xem lại video trước khi gửi AirDrop.
  * **Click chuột phải** lên icon Menu Bar để mở menu nhanh: *Mở danh sách đồng bộ*, *Mở cửa sổ Quay (FaceTime)*, *■ Dừng quay*, *Mở thư mục Recordings*.
  * Khi đang quay, trên Popover có nút mở lại cửa sổ Quay (`❐`) để chỉnh âm lượng hoặc xem preview bất kỳ lúc nào.
* **Quản lý file tạm an toàn:**
  * Video quay tạm được lưu tại `~/Library/Application Support/SyncPhoto/Recordings/` và tự hiện lên đầu danh sách chờ với badge `REC`.
  * Sau khi gửi AirDrop và bấm **Đã nhận (Xong)**, ứng dụng hỏi xác nhận trước khi xoá file tạm trên máy Mac (*Xoá cho nhẹ máy* hoặc *Giữ lại trong Recordings*).

---

## v1.0.0 (2026-12-04)

* Phát hành phiên bản đầu tiên (Universal Binary `arm64` + `x86_64`) kèm App Icon và bộ cài `.dmg` / `.zip`.
* Theo dõi thư viện Apple Photos theo thời gian thực, đóng gói Live Photo chuẩn `.pvt` gửi qua AirDrop sang iPhone giữ nguyên Live Photo & EXIF.
* Xem danh sách, tick chọn ảnh, bỏ qua hoặc hiển thị & khôi phục ảnh đã bỏ qua, banner tự xác nhận sau khi gửi AirDrop.
