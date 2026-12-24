#!/usr/bin/env bash
set -euo pipefail

REPO="stveshawn1/QuotaBar"
INSTALL_DIR="${QUOTABAR_INSTALL_DIR:-/Applications}"
INSTALL_PATH="${INSTALL_DIR}/QuotaBar.app"
TAG="${QUOTABAR_VERSION:-}"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "Error: QuotaBar requires macOS 14 (Sonoma) or later." >&2
  exit 1
fi

if [ -z "$TAG" ]; then
  echo "Resolving latest QuotaBar release..."
  LATEST_URL="$(curl -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")"
  TAG="${LATEST_URL##*/}"
fi

if [ -z "$TAG" ] || [ "$TAG" = "releases" ] || [ "$TAG" = "latest" ]; then
  echo "Error: Could not determine the latest release tag for ${REPO}." >&2
  exit 1
fi

VERSION="${TAG#v}"
ZIP_NAME="QuotaBar-${VERSION}-macos-universal.zip"
ZIP_URL="https://github.com/${REPO}/releases/download/${TAG}/${ZIP_NAME}"
SHA_URL="${ZIP_URL}.sha256"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/quotabar-install.XXXXXX")"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

echo "Downloading ${ZIP_NAME} (${TAG})..."
curl -fsSL "$ZIP_URL" -o "${TMP_DIR}/${ZIP_NAME}"
curl -fsSL "$SHA_URL" -o "${TMP_DIR}/${ZIP_NAME}.sha256"

EXPECTED_SHA="$(awk '{print $1}' "${TMP_DIR}/${ZIP_NAME}.sha256")"
ACTUAL_SHA="$(shasum -a 256 "${TMP_DIR}/${ZIP_NAME}" | awk '{print $1}')"
if [ -z "$EXPECTED_SHA" ] || [ "$EXPECTED_SHA" != "$ACTUAL_SHA" ]; then
  echo "Error: SHA-256 checksum mismatch!" >&2
  echo "  Expected: ${EXPECTED_SHA}" >&2
  echo "  Actual:   ${ACTUAL_SHA}" >&2
  exit 1
fi
echo "SHA-256 verified."

mkdir -p "${TMP_DIR}/extracted"
ditto -x -k "${TMP_DIR}/${ZIP_NAME}" "${TMP_DIR}/extracted"

if [ ! -d "${TMP_DIR}/extracted/QuotaBar.app" ]; then
  echo "Error: QuotaBar.app not found inside archive." >&2
  exit 1
fi

echo "Installing to ${INSTALL_PATH}..."
if [ "${QUOTABAR_NO_LAUNCH:-0}" != "1" ]; then
  pkill -x QuotaBar 2>/dev/null || true
  sleep 0.4
fi

if [ -w "$INSTALL_DIR" ]; then
  rm -rf "$INSTALL_PATH"
  ditto "${TMP_DIR}/extracted/QuotaBar.app" "$INSTALL_PATH"
else
  sudo rm -rf "$INSTALL_PATH"
  sudo ditto "${TMP_DIR}/extracted/QuotaBar.app" "$INSTALL_PATH"
fi

xattr -dr com.apple.quarantine "$INSTALL_PATH" 2>/dev/null || true

if [ "${QUOTABAR_NO_LAUNCH:-0}" != "1" ]; then
  echo "Launching QuotaBar..."
  open -a "$INSTALL_PATH"
fi
echo "Done! QuotaBar ${TAG} is installed at ${INSTALL_PATH}."
