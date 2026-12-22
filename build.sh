#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/SyncPhoto.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$ROOT_DIR/resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ROOT_DIR/resources/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

if [[ -n "${SYNC_PHOTO_VERSION:-}" ]]; then
  plutil -replace CFBundleShortVersionString -string "${SYNC_PHOTO_VERSION#v}" "$CONTENTS_DIR/Info.plist"
fi

clang -arch arm64 -arch x86_64 \
  -fobjc-arc -Wall -Wextra -Werror -O2 \
  -mmacosx-version-min=14.0 \
  -I"$ROOT_DIR/src" \
  -framework Cocoa \
  -framework Photos \
  -framework ServiceManagement \
  -framework UniformTypeIdentifiers \
  -framework ScreenCaptureKit \
  -framework AVFoundation \
  -framework CoreMedia \
  -framework CoreVideo \
  -framework CoreImage \
  "$ROOT_DIR/src/main.m" \
  "$ROOT_DIR/src/AppDelegate.m" \
  "$ROOT_DIR/src/SyncStore.m" \
  "$ROOT_DIR/src/SyncLogStore.m" \
  "$ROOT_DIR/src/SyncTheme.m" \
  "$ROOT_DIR/src/PopoverViewController.m" \
  "$ROOT_DIR/src/MainWindowController.m" \
  "$ROOT_DIR/src/MainSyncViewController.m" \
  "$ROOT_DIR/src/MainRecorderViewController.m" \
  "$ROOT_DIR/src/MainArchiveViewController.m" \
  "$ROOT_DIR/src/MainDiagnosticsViewController.m" \
  "$ROOT_DIR/src/MainSettingsViewController.m" \
  "$ROOT_DIR/src/MainAboutViewController.m" \
  "$ROOT_DIR/src/PhotoLibraryService.m" \
  "$ROOT_DIR/src/AirDropCoordinator.m" \
  "$ROOT_DIR/src/ScreenRecorderService.m" \
  "$ROOT_DIR/src/RecorderPreviewWindowController.m" \
  -o "$MACOS_DIR/SyncPhoto"

codesign --force --deep --sign - "$APP_DIR"

echo "Build thành công (Universal): $APP_DIR"
lipo -info "$MACOS_DIR/SyncPhoto"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x SyncPhoto 2>/dev/null || true
  rm -rf "/Applications/SyncPhoto.app"
  cp -R "$APP_DIR" "/Applications/SyncPhoto.app"
  echo "Đã cài đặt vào: /Applications/SyncPhoto.app"
fi
