#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$APP_DIR/../.." && pwd)"
OUT_APP="${OUT_APP:-${REPO_ROOT}/build/SFA14Control.app}"
SIGN_IDENTITY="${SFA14_SIGN_IDENTITY:--}"

# Preflight: fail early with a clear message when a required macOS tool is missing.
for tool in swift swiftc sips iconutil codesign; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: required tool not found in PATH: $tool" >&2; exit 1; }
done
[[ -n "$SIGN_IDENTITY" ]] || { echo "ERROR: SFA14_SIGN_IDENTITY must not be empty (use '-' for ad-hoc)" >&2; exit 1; }

# OUT_APP whitelist: only *.app bundles under <repo>/build, $HOME or /tmp are accepted.
OUT_APP="${OUT_APP%/}"
case "$OUT_APP" in
  /*) ;;
  *) OUT_APP="$PWD/$OUT_APP" ;;
esac
OUT_BASE="$(basename "$OUT_APP")"
[[ "$OUT_BASE" == *.app && "$OUT_BASE" != ".app" ]] || {
  echo "ERROR: OUT_APP must be a *.app bundle path: $OUT_APP" >&2
  exit 1
}
lex_ok=0
for root in "$REPO_ROOT/build" "$HOME" "/tmp" "/private/tmp"; do
  if [[ "$OUT_APP" == "$root/"* ]]; then lex_ok=1; break; fi
done
if [[ "$lex_ok" != 1 ]]; then
  echo "ERROR: refusing OUT_APP outside <repo>/build, HOME or /tmp: $OUT_APP" >&2
  exit 1
fi
OUT_DIR="$(dirname "$OUT_APP")"
mkdir -p "$OUT_DIR"
OUT_DIR_REAL="$(cd "$OUT_DIR" && pwd -P)"
OUT_REAL="$OUT_DIR_REAL/$OUT_BASE"
real_ok=0
for root in "$REPO_ROOT/build" "$HOME" "/tmp" "/private/tmp"; do
  root_real="$(cd "$root" 2>/dev/null && pwd -P || true)"
  if [[ -n "$root_real" && "$OUT_REAL" == "$root_real/"* ]]; then real_ok=1; break; fi
done
if [[ "$real_ok" != 1 ]]; then
  echo "ERROR: refusing OUT_APP after resolving symlinks: $OUT_REAL" >&2
  exit 1
fi
if [[ "$OUT_REAL" == "$APP_DIR" || "$OUT_REAL" == "$REPO_ROOT" || "$OUT_REAL" == "$HOME" ]]; then
  echo "ERROR: refusing to remove protected path: $OUT_REAL" >&2
  exit 1
fi

rm -rf "$OUT_REAL"
mkdir -p "$OUT_REAL/Contents/MacOS" "$OUT_REAL/Contents/Resources"
cp "$APP_DIR/Info.plist" "$OUT_REAL/Contents/Info.plist"

ICON_WORK="$(mktemp -d /tmp/sfa14-icon.XXXXXX)"
trap 'rm -rf "$ICON_WORK"' EXIT
ICON_PNG="$ICON_WORK/AppIcon-1024.png"
ICONSET="$ICON_WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
swift "$APP_DIR/make-icon.swift" "$ICON_PNG"
for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$ICON_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  sips -z $((sz * 2)) $((sz * 2)) "$ICON_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$OUT_REAL/Contents/Resources/AppIcon.icns"

swiftc -O -parse-as-library -warnings-as-errors \
  -target arm64-apple-macosx14.0 \
  -framework SwiftUI \
  -framework AppKit \
  "$APP_DIR/Sources/Shell.swift" \
  "$APP_DIR/Sources/SFA14ControlApp.swift" \
  -o "$OUT_REAL/Contents/MacOS/SFA14Control"

codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$OUT_REAL"
codesign --verify --strict "$OUT_REAL"
echo "Built: $OUT_REAL (identity: $SIGN_IDENTITY)"
file "$OUT_REAL/Contents/MacOS/SFA14Control"
