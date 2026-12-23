#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="miFel"
OUTPUT_APP="${1:-$HOME/Applications/${APP_NAME}.app}"
SCRATCH_DIR="$(mktemp -d /tmp/mifel-release-XXXXXX)"

cleanup() {
    rm -rf "$SCRATCH_DIR" "$PROJECT_DIR/.build"
}
trap cleanup EXIT

# Select SDK compatible with CLT-only Macs (macOS 27.2 SDK requires Xcode-only SwiftUIMacros plugin)
if [[ -z "${SDKROOT:-}" ]]; then
    if [[ ! -d "/Applications/Xcode.app" && -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
        export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
    fi
fi

export CLANG_MODULE_CACHE_PATH="$SCRATCH_DIR/clang-cache"

echo "[miFel] Building release binary..."
swift build \
    --package-path "$PROJECT_DIR" \
    -c release \
    --disable-sandbox \
    --scratch-path "$SCRATCH_DIR/build" \
    --cache-path "$SCRATCH_DIR/spm-cache" \
    --config-path "$SCRATCH_DIR/spm-cfg" \
    --security-path "$SCRATCH_DIR/spm-sec"

BIN_DIR="$(swift build \
    --package-path "$PROJECT_DIR" \
    -c release \
    --disable-sandbox \
    --scratch-path "$SCRATCH_DIR/build" \
    --cache-path "$SCRATCH_DIR/spm-cache" \
    --config-path "$SCRATCH_DIR/spm-cfg" \
    --security-path "$SCRATCH_DIR/spm-sec" \
    --show-bin-path)"
BIN_PATH="$BIN_DIR/${APP_NAME}"
if [[ ! -x "$BIN_PATH" ]]; then
    BIN_PATH="$(find "$SCRATCH_DIR/build" -type f -iname "${APP_NAME}" -perm -111 | head -n 1)"
fi
if [[ -z "$BIN_PATH" || ! -x "$BIN_PATH" ]]; then
    echo "[miFel] Error: release binary not found under $BIN_DIR." >&2
    exit 1
fi

STAGED_APP="$SCRATCH_DIR/${APP_NAME}.app"
echo "[miFel] Assembling and signing ${APP_NAME}.app..."
mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"

cp "$BIN_PATH" "$STAGED_APP/Contents/MacOS/${APP_NAME}"
cp "$PROJECT_DIR/Resources/Info.plist" "$STAGED_APP/Contents/Info.plist"
cp "$PROJECT_DIR/Resources/AppIcon.icns" "$STAGED_APP/Contents/Resources/AppIcon.icns"
chmod +x "$STAGED_APP/Contents/MacOS/${APP_NAME}"

SIGN_ID="${MIFEL_SIGN_IDENTITY:--}"
echo "[miFel] Signing bundle with identity: ${SIGN_ID}..."
codesign --force --deep --sign "$SIGN_ID" "$STAGED_APP"
codesign --verify --verbose=2 "$STAGED_APP"

if [[ "$OUTPUT_APP" != *.app ]]; then
    echo "[miFel] Error: OUTPUT_APP must end with .app: $OUTPUT_APP" >&2
    exit 1
fi
mkdir -p "$(dirname "$OUTPUT_APP")"
rm -rf "$OUTPUT_APP"
cp -R "$STAGED_APP" "$OUTPUT_APP"

echo "[miFel] Done: ${OUTPUT_APP} (build artifacts cleaned)"
