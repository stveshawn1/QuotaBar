#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/.build"
APP_BUNDLE="$BUILD_DIR/QuotaBar.app"
INSTALL_PATH="/Applications/QuotaBar.app"

DO_INSTALL=false
DO_RUN=false
DO_UNIVERSAL=false
DO_ZIP=false

for arg in "$@"; do
  case "$arg" in
    --install)   DO_INSTALL=true ;;
    --run)       DO_RUN=true ;;
    --universal) DO_UNIVERSAL=true ;;
    --zip)       DO_ZIP=true ;;
    -h|--help)
      cat <<'EOF'
Usage: ./build.sh [options]

Options:
  --install     Copy compiled QuotaBar.app into /Applications (restarts if running)
  --run         Launch QuotaBar.app after build/install
  --universal   Build a universal macOS binary (arm64 + x86_64)
  --zip         Create a release archive under .build/
  -h, --help    Show this help message
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

SOURCES=(
  "$ROOT_DIR"/Sources/Models/*.swift
  "$ROOT_DIR"/Sources/Pet/*.swift
  "$ROOT_DIR"/Sources/Providers/*.swift
  "$ROOT_DIR"/Sources/Store/*.swift
  "$ROOT_DIR"/Sources/UI/*.swift
  "$ROOT_DIR"/Sources/main.swift
)

COMMON_FLAGS=(
  -O
  -framework AppKit
  -framework SwiftUI
  -framework Combine
  -framework ImageIO
  -lsqlite3
)

compile_arch() {
  local arch="$1"
  local out="$2"
  echo "Compiling QuotaBar ($arch)..."
  swiftc \
    "${COMMON_FLAGS[@]}" \
    -target "${arch}-apple-macosx14.0" \
    "${SOURCES[@]}" \
    -o "$out"
}

if $DO_UNIVERSAL; then
  mkdir -p "$BUILD_DIR/bin"
  compile_arch "arm64" "$BUILD_DIR/bin/QuotaBar-arm64"
  compile_arch "x86_64" "$BUILD_DIR/bin/QuotaBar-x86_64"
  lipo -create \
    "$BUILD_DIR/bin/QuotaBar-arm64" \
    "$BUILD_DIR/bin/QuotaBar-x86_64" \
    -output "$APP_BUNDLE/Contents/MacOS/QuotaBar"
else
  compile_arch "$(uname -m)" "$APP_BUNDLE/Contents/MacOS/QuotaBar"
fi

cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/QuotaBar.icns" "$APP_BUNDLE/Contents/Resources/"
if [ -d "$ROOT_DIR/Resources/Icons" ]; then
  rm -rf "$APP_BUNDLE/Contents/Resources/Icons"
  cp -R "$ROOT_DIR/Resources/Icons" "$APP_BUNDLE/Contents/Resources/Icons"
fi

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

if $DO_ZIP; then
  VERSION=$(defaults read "$APP_BUNDLE/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "dev")
  ARCH_TAG=$($DO_UNIVERSAL && echo "universal" || uname -m)
  ZIP_PATH="$BUILD_DIR/QuotaBar-${VERSION}-macos-${ARCH_TAG}.zip"
  rm -f "$ZIP_PATH"
  ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"
  (cd "$BUILD_DIR" && shasum -a 256 "$(basename "$ZIP_PATH")" > "${ZIP_PATH}.sha256")
  echo "Packaged: $ZIP_PATH"
fi

if $DO_INSTALL; then
  echo "Installing to $INSTALL_PATH..."
  pkill -x QuotaBar 2>/dev/null || true
  sleep 0.4
  rm -rf "$INSTALL_PATH"
  ditto "$APP_BUNDLE" "$INSTALL_PATH"
  echo "Installed: $INSTALL_PATH"
fi

if $DO_RUN; then
  TARGET="$APP_BUNDLE"
  if $DO_INSTALL; then
    TARGET="$INSTALL_PATH"
  fi
  open -a "$TARGET"
  echo "Launched: $TARGET"
fi

echo "Done!"
