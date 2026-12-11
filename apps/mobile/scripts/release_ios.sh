#!/usr/bin/env bash
# Build prod IPA + upload to TestFlight.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

"$SCRIPT_DIR/build_ios.sh"

mkdir -p "$MOBILE_ROOT/release_artifacts"
IPA_SRC="$(ls -1t "$MOBILE_ROOT"/build/ios/ipa/*.ipa | head -1)"
IPA_DST="$MOBILE_ROOT/release_artifacts/$(basename "$IPA_SRC")"
cp -f "$IPA_SRC" "$IPA_DST"

"$SCRIPT_DIR/upload_ios.sh" "$IPA_DST"
