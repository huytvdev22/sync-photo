#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/SyncPhoto.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"

cp "$ROOT_DIR/resources/Info.plist" "$CONTENTS_DIR/Info.plist"

clang -fobjc-arc -Wall -Wextra -Werror -O2 \
  -mmacosx-version-min=14.0 \
  -I"$ROOT_DIR/src" \
  -framework Cocoa \
  -framework Photos \
  -framework ServiceManagement \
  -framework UniformTypeIdentifiers \
  "$ROOT_DIR/src/main.m" \
  "$ROOT_DIR/src/AppDelegate.m" \
  "$ROOT_DIR/src/PopoverViewController.m" \
  "$ROOT_DIR/src/PhotoLibraryService.m" \
  "$ROOT_DIR/src/AirDropCoordinator.m" \
  "$ROOT_DIR/src/SyncStore.m" \
  -o "$MACOS_DIR/SyncPhoto"

codesign --force --deep --sign - "$APP_DIR"

echo "Build thành công: $APP_DIR"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x SyncPhoto 2>/dev/null || true
  rm -rf "/Applications/SyncPhoto.app"
  cp -R "$APP_DIR" "/Applications/SyncPhoto.app"
  echo "Đã cài đặt vào: /Applications/SyncPhoto.app"
fi
