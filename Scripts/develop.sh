#!/usr/bin/env bash
# Created by Tyler Hillsman on 12/02/26.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WRAPPER="$HOME/Developer/StudioManager/scripts/development-storage.py"
if [[ -z "${STUDIO_BUILD_LANE:-}" && -f "$WRAPPER" && "${CI:-}" != true ]]; then
  exec python3 "$WRAPPER" run --project "$ROOT" --task "transactions-${1:-build}" -- "$0" "$@"
fi
cd "$ROOT"
CACHE_ROOT=${STUDIO_DERIVED_DATA:-"$ROOT/.build/swift-cache"}
mkdir -p "$CACHE_ROOT/ModuleCache.noindex"
COMMON=(--scratch-path "$CACHE_ROOT/SwiftPM-build" --cache-path "$CACHE_ROOT/SwiftPMCache" -Xswiftc -module-cache-path -Xswiftc "$CACHE_ROOT/ModuleCache.noindex")
case "${1:-build}" in
  build) swift build "${COMMON[@]}" ;;
  test) swift test "${COMMON[@]}" ;;
  package) "$ROOT/Scripts/package_app.sh" debug ;;
  icon) swift -module-cache-path "$CACHE_ROOT/ModuleCache.noindex" "$ROOT/Scripts/Icon.swift" "$ROOT"; iconutil -c icns "$ROOT/.build/Transactions.iconset" -o "$ROOT/Resources/Transactions.icns" ;;
  *) echo "Usage: Scripts/develop.sh [build|test|package|icon]" >&2; exit 2 ;;
esac
