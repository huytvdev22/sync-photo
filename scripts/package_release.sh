#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-v1.0.0}"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/SyncPhoto.app"
STAGE_DIR="$BUILD_DIR/dmg-stage"
DMG_PATH="$BUILD_DIR/SyncPhoto-${VERSION}-macOS.dmg"
ZIP_PATH="$BUILD_DIR/SyncPhoto-${VERSION}-macOS.zip"

SYNC_PHOTO_VERSION="${VERSION#v}" "$ROOT_DIR/build.sh"

rm -rf "$STAGE_DIR" "$DMG_PATH" "$ZIP_PATH"
mkdir -p "$STAGE_DIR"

cp -R "$APP_DIR" "$STAGE_DIR/SyncPhoto.app"
ln -s /Applications "$STAGE_DIR/Applications"

cat << 'EOF' > "$STAGE_DIR/HUONG-DAN-CAI-DAT.txt"
HƯỚNG DẪN CÀI ĐẶT SYNCPHOTO
===========================

1. Kéo thả "SyncPhoto.app" vào thư mục "Applications".
2. Nếu macOS báo "không thể mở vì không xác minh được nhà phát triển"
   (do ứng dụng chưa ký chứng chỉ Apple Developer trả phí):
   - Cách 1: Mở Terminal và chạy 1 lệnh:
     xattr -cr /Applications/SyncPhoto.app
   - Cách 2: Mở System Settings > Privacy & Security, kéo xuống bấm "Open Anyway".
3. Mở SyncPhoto từ Applications, cấp quyền "Allow Full Access" cho Photos.
EOF

hdiutil create \
  -volname "SyncPhoto ${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

rm -rf "$STAGE_DIR"

echo "Đã đóng gói:"
ls -lh "$DMG_PATH" "$ZIP_PATH"
