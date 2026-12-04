# Lịch sử phát hành SyncPhoto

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
