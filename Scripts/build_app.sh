#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/Mega-ASR Mac.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS"
mkdir -p "$RESOURCES"

xcrun swiftc \
  -target arm64-apple-macos13.0 \
  -parse-as-library \
  -O \
  -framework SwiftUI \
  -framework AppKit \
  -framework AVFoundation \
  -framework Speech \
  "$ROOT_DIR"/Sources/MegaASRMac/*.swift \
  -o "$MACOS/MegaASRMac"

cp "$ROOT_DIR/Info.plist" "$CONTENTS/Info.plist"
cp "$ROOT_DIR/Assets/AppIcon.icns" "$RESOURCES/AppIcon.icns"
echo "Built: $APP_DIR"
