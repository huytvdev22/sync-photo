#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$SCRIPT_DIR/ScreenRecorderTest.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"

cp "$SCRIPT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"

clang -fobjc-arc -Wall -Wextra -Werror -O2 \
  -mmacosx-version-min=14.0 \
  -framework Cocoa \
  -framework CoreImage \
  -framework ScreenCaptureKit \
  -framework AVFoundation \
  -framework AVFAudio \
  -framework CoreMedia \
  -framework CoreVideo \
  -framework CoreAudio \
  -framework AudioToolbox \
  "$SCRIPT_DIR/main.m" \
  -o "$MACOS_DIR/ScreenRecorderTest"

codesign --force --deep --sign - "$APP_DIR"

echo "Built: $APP_DIR"
