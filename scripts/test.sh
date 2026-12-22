#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/.build"
TEST_BIN="$BUILD_DIR/AgentHUDTests"

mkdir -p "$BUILD_DIR"

echo "Compiling AgentHUD test suite..."
swiftc \
  -target "$(uname -m)-apple-macosx14.0" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Combine \
  -framework ImageIO \
  -lsqlite3 \
  "$ROOT_DIR"/Sources/Models/*.swift \
  "$ROOT_DIR"/Sources/Pet/*.swift \
  "$ROOT_DIR"/Sources/Providers/*.swift \
  "$ROOT_DIR"/Tests/AgentHUDTests.swift \
  -o "$TEST_BIN"

echo "Running tests..."
"$TEST_BIN"
