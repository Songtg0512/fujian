#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-v1.3.0}"
ARCH="universal"

cd "$ROOT"
./scripts/build-app.sh release --universal

APP_PATH="$ROOT/dist/浮笺.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Error: $APP_PATH not found" >&2
  exit 1
fi

lipo -info "$APP_PATH/Contents/MacOS/FuJian" "$APP_PATH/Contents/MacOS/fujian-cli"

DMG_NAME="FuJian-${VERSION}-macOS-${ARCH}.dmg"
ZIP_NAME="FuJian-${VERSION}-macOS-${ARCH}.zip"
DMG_PATH="$ROOT/dist/$DMG_NAME"
ZIP_PATH="$ROOT/dist/$ZIP_NAME"
CHECKSUM_PATH="$ROOT/dist/SHA256SUMS.txt"

rm -f "$DMG_PATH" "$ZIP_PATH" "$CHECKSUM_PATH"

# 1. Build macOS ZIP archive preserving resource forks and bundle permissions
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"

# 2. Build macOS drag-to-Applications DMG installer
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/fujian-dmg.XXXXXX")"
trap 'rm -rf "$STAGE_DIR"' EXIT

ditto "$APP_PATH" "$STAGE_DIR/浮笺.app"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create \
  -volname "浮笺 FuJian ${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

(
  cd "$ROOT/dist"
  shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > "$CHECKSUM_PATH"
)

echo "Packaged:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$CHECKSUM_PATH"
cat "$CHECKSUM_PATH"
