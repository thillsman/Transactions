#!/usr/bin/env bash
# Created by Tyler Hillsman on 12/02/26.
# Adapted from the macos-spm-app-packaging skill's app bundle template.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WRAPPER="$HOME/Developer/StudioManager/scripts/development-storage.py"
if [[ -z "${STUDIO_BUILD_LANE:-}" && -f "$WRAPPER" && "${CI:-}" != true ]]; then
  exec python3 "$WRAPPER" run --project "$ROOT" --task transactions-package -- "$0" "$@"
fi
cd "$ROOT"
source "$ROOT/version.env"
CONF=${1:-debug}
ARCH_LIST=( ${ARCHES:-$(uname -m)} )
CACHE_ROOT=${STUDIO_DERIVED_DATA:-"$ROOT/.build/swift-cache"}
OUTPUT_DIRECTORY=${OUTPUT_DIRECTORY:-"$ROOT/dist"}
mkdir -p "$CACHE_ROOT/ModuleCache.noindex" "$OUTPUT_DIRECTORY"
BINARIES=()
for ARCH in "${ARCH_LIST[@]}"; do
  FLAGS=(--scratch-path "$CACHE_ROOT/SwiftPM-build-$ARCH" --cache-path "$CACHE_ROOT/SwiftPMCache" --configuration "$CONF" --arch "$ARCH" -Xswiftc -module-cache-path -Xswiftc "$CACHE_ROOT/ModuleCache.noindex")
  if [[ "$CONF" == release ]]; then FLAGS+=(-Xswiftc -g); fi
  swift build "${FLAGS[@]}"
  BIN_DIR=$(swift build "${FLAGS[@]}" --show-bin-path)
  BINARIES+=("$BIN_DIR/Transactions")
done
APP="$OUTPUT_DIRECTORY/Transactions.app"
# This path is always a generated app bundle within dist, never an installed app.
if [[ -e "$APP" ]]; then rm -rf "$APP"; fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [[ ${#BINARIES[@]} -gt 1 ]]; then
  lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/Transactions"
else
  cp "${BINARIES[0]}" "$APP/Contents/MacOS/Transactions"
fi
for ARCH in "${ARCH_LIST[@]}"; do
  lipo "$APP/Contents/MacOS/Transactions" -verify_arch "$ARCH"
done
chmod +x "$APP/Contents/MacOS/Transactions"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $MARKETING_VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
if [[ -f "$ROOT/Resources/Transactions.icns" ]]; then cp "$ROOT/Resources/Transactions.icns" "$APP/Contents/Resources/Transactions.icns"; fi
if [[ -d "$BIN_DIR/Transactions_Transactions.bundle" ]]; then
  cp -R "$BIN_DIR/Transactions_Transactions.bundle" "$APP/Contents/Resources/"
fi
xattr -cr "$APP"
IDENTITY=${APP_IDENTITY:--}
if [[ "$IDENTITY" == "-" ]]; then
  codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
else
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"
printf '%s\n' "$APP"
