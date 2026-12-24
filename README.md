# SyncPhoto

Ứng dụng Menu Bar nhỏ gọn cho macOS (viết bằng Objective-C, native AppKit & PhotoKit) giúp theo dõi ảnh/Live Photo mới trong ứng dụng **Photos** (ví dụ ảnh chụp khi gọi FaceTime) và gửi nhanh qua **AirDrop** sang iPhone mà vẫn giữ nguyên **Live Photo** cùng thông tin EXIF/metadata cho Google Photos.

## Tính năng chính

* **Cửa sổ chính 2 cột tối giản (`v1.3.0`):** Song song với Menu Bar Popover nhanh, mở Cửa sổ chính từ nút `⤢` trên Popover, chuột phải icon Menu Bar hoặc **`Cmd + 1`** để duyệt ảnh dạng lưới lớn, quay màn hình (gộp gọn trong tab **Quay màn hình**), quản lý ảnh đã bỏ qua / `Recordings/`, kiểm tra 3 quyền macOS + nhật ký và tuỳ chỉnh giao diện tối sâu hoặc theo hệ thống.
* **Chạy gọn trên Menu Bar (`LSUIElement`):** Khi đóng cửa sổ chính app chạy ngầm trên Menu Bar, tự hiện trên Dock khi mở cửa sổ lớn để `Cmd + Tab` thuận tiện.
* **Theo dõi Photos Library theo thời gian thực:** Tự động phát hiện ảnh mới qua `PHPhotoLibraryChangeObserver` tính từ mốc thời gian bạn thiết lập.
* **Giữ nguyên Live Photo & metadata:** Tự động đóng gói cặp ảnh + video của Live Photo thành gói `.pvt` (`metadata.plist` + ảnh + video) trước khi truyền qua AirDrop, tránh tình trạng iPhone tách làm 1 ảnh tĩnh và 1 video rời.
* **Xem trước & chọn lọc trước khi gửi:** Hiển thị thumbnail, phân loại (`LIVE`, `VIDEO`, `ẢNH`), ngày giờ chụp, độ phân giải; cho phép tick chọn từng ảnh, chọn tất cả hoặc bỏ qua các ảnh không muốn gửi.
* **Tự xác nhận sau khi AirDrop:** Sau khi đẩy sang AirDrop, app giữ trạng thái chờ bạn bấm **Đã nhận (Xong)** trước khi đánh dấu đã đồng bộ — có sẵn nút **Gửi lại** nếu iPhone lỡ rớt hoặc bấm nhầm Decline.
* **Quay màn hình thông minh kèm ghi âm 2 chiều (`ScreenCaptureKit` + `AVCaptureSession`):**
  * Bấm **`● Quay`** trong Popover (hoặc **click chuột phải** lên icon Menu Bar → *Mở tab Quay màn hình*) để mở thẳng tab **Quay màn hình** trong Cửa sổ chính; hỗ trợ ô tìm kiếm (`NSSearchField`) lọc realtime cửa sổ (FaceTime, Zalo, Meet...), tự động quay **Dọc / Ngang** (`720p` / `1080p`, hoặc cố định `16:9` / `9:16`).
  * **Cấu hình màn hình quay (Preset) & gợi ý Menu Bar:** Lưu preset vào `state.json` (có sẵn FaceTime, tuỳ chọn lọc tiêu đề & *chỉ gợi ý khi App mở ≥ 2 cửa sổ*). `WindowWatcherService` theo dõi nhẹ bằng `CGWindowListCopyWindowInfo` (chỉ quét khi không đang quay và có app preset đang chạy), đổi nhãn Menu Bar thành **`● Quay <Tên>?`** kèm banner 3 nút (**`● Quay ngay`**, **`Tuỳ chỉnh`**, **`Bỏ qua`**) ở đầu Popover.
  * **Tự động dừng khi kết thúc cuộc gọi:** Mặc định tự dừng & lưu MP4 khi cửa sổ đang quay bị đóng; có thêm tuỳ chọn tự dừng khi im lặng cả 2 chiều quá `20s` (tuỳ chỉnh được).
  * Ghi âm đồng thời tiếng đầu bên kia (System Audio) và Microphone (có chọn thiết bị Mic & tuỳ chọn Auto-Ducking), kéo thanh **Âm lượng App** / **Âm lượng Mic** (`0% – 200%`) theo thời gian thực.
  * Có nút **`Mở video vừa quay`** ngay trong tab **Quay màn hình** và nút **`▶`** trên từng dòng `REC` trong danh sách để xem lại trước khi gửi; sau khi xác nhận đã nhận trên iPhone, ứng dụng sẽ **hỏi trước khi xoá** file tạm trên Mac cho nhẹ máy.
* **Bộ lọc & tiện ích nhanh (menu `⚙`):**
  * Bỏ qua ảnh chụp màn hình (`Screenshot`)
  * Bao gồm / loại trừ Video thường
  * Hiển thị ảnh đã bỏ qua (xem lại các ảnh từng bấm "Bỏ qua đã chọn", hỗ trợ khôi phục hoặc gửi lại AirDrop)
  * Quét lại 24 giờ gần đây / 7 ngày gần đây / Quét tất cả ảnh chưa sync (từ đầu) / Đặt mốc từ lúc này
  * Đánh dấu tất cả ảnh đang chờ là đã đồng bộ
  * Khởi động cùng macOS (`SMAppService`)

## Yêu cầu

* macOS 14.0 trở lên (hỗ trợ cả **Apple Silicon `arm64`** và **Intel `x86_64`** — Universal Binary)
* Để tự build từ source: Xcode Command Line Tools (`clang`, `codesign`)

## Cài đặt nhanh từ GitHub Releases (khuyên dùng cho máy Mac khác)

1. Tải file `SyncPhoto-vX.Y.Z-macOS.dmg` ở mục **Releases** trên GitHub.
2. Mở file `.dmg` và kéo thả `SyncPhoto.app` vào thư mục `Applications`.
3. Do ứng dụng ký ad-hoc (chưa có chứng chỉ Apple Developer trả phí), lần đầu mở macOS có thể cảnh báo không xác minh được nhà phát triển. Mở Terminal và chạy:

```zsh
xattr -cr /Applications/SyncPhoto.app
```

*(Hoặc vào **System Settings → Privacy & Security** bấm **Open Anyway**).*

## Build từ mã nguồn và đóng gói

Build ứng dụng Universal (`arm64` + `x86_64`) vào `build/SyncPhoto.app`:

```zsh
./build.sh
open build/SyncPhoto.app
```

Cài đặt cố định vào `/Applications/SyncPhoto.app`:

```zsh
./build.sh --install
open /Applications/SyncPhoto.app
```

Đóng gói file cài `.dmg` và `.zip` tại máy:

```zsh
./scripts/package_release.sh v1.3.0
```

## Hướng dẫn sử dụng

1. Khi mở lần đầu, cấp quyền **Allow Full Access** cho `SyncPhoto` để đọc thư viện Photos.
2. Mặc định ứng dụng bắt đầu theo dõi từ **thời điểm chạy lần đầu**. Nếu muốn kiểm tra lại ảnh vừa chụp trước đó, bấm icon **SyncPhoto** trên Menu Bar → **`⚙`** → chọn **Quét lại 24 giờ gần đây** (hoặc **7 ngày gần đây**).
3. Tick chọn các ảnh cần đồng bộ và bấm **Gửi X ảnh qua AirDrop**.
4. Sau khi iPhone nhận đủ ảnh, bấm **Đã nhận (Xong)** trên banner xác nhận phía trên danh sách.

## Cấu trúc thư mục

* `src/` — Mã nguồn ứng dụng:
  * `main.m`, `AppDelegate.*`: Khởi tạo Menu Bar (`NSStatusItem`), Popover và điều phối Cửa sổ chính
  * `MainWindowController.*`, `Main*ViewController.*`: Cửa sổ chính 2 cột với 6 tab (*Đồng bộ*, *Quay màn hình*, *Thư viện & Tệp*, *Chẩn đoán*, *Cài đặt*, *Thông tin*)
  * `SyncTheme.*`, `SyncLogStore.*`: Hệ màu/control phong cách dark tối giản và nhật ký sự kiện trong phiên
  * `PopoverViewController.*`: Giao diện Popover nhanh trên Menu Bar
  * `PhotoLibraryService.*`: Xin quyền, lắng nghe thay đổi Photos Library, xuất ảnh và đóng gói `.pvt`
  * `AirDropCoordinator.*`: Gọi `NSSharingService` AirDrop và dọn file xuất tạm
  * `ScreenRecorderService.*`, `WindowWatcherService.*`: Quay cửa sổ ứng dụng kèm ghi âm 2 chiều, tự động dừng và theo dõi nhẹ gợi ý quay nhanh trên Menu Bar
  * `SyncStore.*`: Lưu trạng thái và lịch sử ID đã đồng bộ tại `~/Library/Application Support/SyncPhoto/state.json`
* `resources/Info.plist` — Khai báo thông tin bundle và quyền truy cập Photos
* `build.sh` — Script biên dịch, ad-hoc codesign và tuỳ chọn cài vào `/Applications`
* `spike-airdrop-test/` — Bản thử nghiệm kiểm chứng ban đầu cho việc gửi Live Photo `.pvt` qua AirDrop
