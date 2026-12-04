# SyncPhoto

Ứng dụng Menu Bar nhỏ gọn cho macOS (viết bằng Objective-C, native AppKit & PhotoKit) giúp theo dõi ảnh/Live Photo mới trong ứng dụng **Photos** (ví dụ ảnh chụp khi gọi FaceTime) và gửi nhanh qua **AirDrop** sang iPhone mà vẫn giữ nguyên **Live Photo** cùng thông tin EXIF/metadata cho Google Photos.

## Tính năng chính

* **Chạy gọn trên Menu Bar (`LSUIElement`):** Không chiếm thanh Dock, hiển thị số lượng ảnh mới chưa đồng bộ ngay cạnh icon trên góc phải màn hình.
* **Theo dõi Photos Library theo thời gian thực:** Tự động phát hiện ảnh mới qua `PHPhotoLibraryChangeObserver` tính từ mốc thời gian bạn thiết lập.
* **Giữ nguyên Live Photo & metadata:** Tự động đóng gói cặp ảnh + video của Live Photo thành gói `.pvt` (`metadata.plist` + ảnh + video) trước khi truyền qua AirDrop, tránh tình trạng iPhone tách làm 1 ảnh tĩnh và 1 video rời.
* **Xem trước & chọn lọc trước khi gửi:** Hiển thị thumbnail, phân loại (`LIVE`, `VIDEO`, `ẢNH`), ngày giờ chụp, độ phân giải; cho phép tick chọn từng ảnh, chọn tất cả hoặc bỏ qua các ảnh không muốn gửi.
* **Tự xác nhận sau khi AirDrop:** Sau khi đẩy sang AirDrop, app giữ trạng thái chờ bạn bấm **Đã nhận (Xong)** trước khi đánh dấu đã đồng bộ — có sẵn nút **Gửi lại** nếu iPhone lỡ rớt hoặc bấm nhầm Decline.
* **Bộ lọc & tiện ích nhanh (menu `⚙`):**
  * Bỏ qua ảnh chụp màn hình (`Screenshot`)
  * Bao gồm / loại trừ Video thường
  * Hiển thị ảnh đã bỏ qua (xem lại các ảnh từng bấm "Bỏ qua đã chọn", hỗ trợ khôi phục hoặc gửi lại AirDrop)
  * Quét lại 24 giờ gần đây / 7 ngày gần đây / Quét tất cả ảnh chưa sync (từ đầu) / Đặt mốc từ lúc này
  * Đánh dấu tất cả ảnh đang chờ là đã đồng bộ
  * Khởi động cùng macOS (`SMAppService`)

## Yêu cầu

* macOS 14.0 trở lên
* Xcode Command Line Tools (có `clang` và `codesign`)

## Build và cài đặt

Build ứng dụng vào `build/SyncPhoto.app`:

```zsh
./build.sh
open build/SyncPhoto.app
```

Cài đặt cố định vào `/Applications/SyncPhoto.app`:

```zsh
./build.sh --install
open /Applications/SyncPhoto.app
```

## Hướng dẫn sử dụng

1. Khi mở lần đầu, cấp quyền **Allow Full Access** cho `SyncPhoto` để đọc thư viện Photos.
2. Mặc định ứng dụng bắt đầu theo dõi từ **thời điểm chạy lần đầu**. Nếu muốn kiểm tra lại ảnh vừa chụp trước đó, bấm icon **SyncPhoto** trên Menu Bar → **`⚙`** → chọn **Quét lại 24 giờ gần đây** (hoặc **7 ngày gần đây**).
3. Tick chọn các ảnh cần đồng bộ và bấm **Gửi X ảnh qua AirDrop**.
4. Sau khi iPhone nhận đủ ảnh, bấm **Đã nhận (Xong)** trên banner xác nhận phía trên danh sách.

## Cấu trúc thư mục

* `src/` — Mã nguồn ứng dụng:
  * `main.m`, `AppDelegate.*`: Khởi tạo Menu Bar (`NSStatusItem`) và Popover
  * `PopoverViewController.*`: Giao diện danh sách thumbnail, chọn ảnh, xác nhận gửi và menu cài đặt
  * `PhotoLibraryService.*`: Xin quyền, lắng nghe thay đổi Photos Library, xuất ảnh và đóng gói `.pvt`
  * `AirDropCoordinator.*`: Gọi `NSSharingService` AirDrop và dọn file xuất tạm
  * `SyncStore.*`: Lưu trạng thái và lịch sử ID đã đồng bộ tại `~/Library/Application Support/SyncPhoto/state.json`
* `resources/Info.plist` — Khai báo thông tin bundle và quyền truy cập Photos
* `build.sh` — Script biên dịch, ad-hoc codesign và tuỳ chọn cài vào `/Applications`
* `spike-airdrop-test/` — Bản thử nghiệm kiểm chứng ban đầu cho việc gửi Live Photo `.pvt` qua AirDrop
