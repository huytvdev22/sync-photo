#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$SCRIPT_DIR/LivePhotoAirDropTest.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"

cp "$SCRIPT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"

clang -fobjc-arc -Wall -Wextra -O2 \
  -mmacosx-version-min=14.0 \
  -framework Cocoa \
  -framework Photos \
  -framework UniformTypeIdentifiers \
  "$SCRIPT_DIR/main.m" \
  -o "$MACOS_DIR/LivePhotoAirDropTest"

# Ad-hoc codesign để macOS TCC lưu quyền Photos ổn định theo bundle identifier
codesign --force --deep --sign - "$APP_DIR"

echo "Built: $APP_DIR"
