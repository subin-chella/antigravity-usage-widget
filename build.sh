#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="AntigravityUsage.app"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/$APP_NAME"
ARCH="$(uname -m)"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"

echo "Compiling AntigravityUsage for $ARCH..."
mkdir -p /tmp/antigravity-usage-module-cache
swiftc -O \
    -module-cache-path /tmp/antigravity-usage-module-cache \
    -target "${ARCH}-apple-macosx13.0" \
    "$ROOT_DIR/Sources/Models.swift" \
    "$ROOT_DIR/Sources/UsageService.swift" \
    "$ROOT_DIR/Sources/UsageCardView.swift" \
    "$ROOT_DIR/Sources/DesktopWidgetWindow.swift" \
    "$ROOT_DIR/Sources/main.swift" \
    -framework AppKit \
    -framework SwiftUI \
    -framework Combine \
    -o "$APP_DIR/Contents/MacOS/AntigravityUsage"

# Ad-hoc code sign so macOS allows clean execution
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "Built: $APP_DIR"

if [[ "${1:-}" == "--install" ]]; then
    DEST="/Applications/$APP_NAME"
    rm -rf "$DEST"
    cp -R "$APP_DIR" "$DEST"
    echo "Installed to: $DEST"
fi
