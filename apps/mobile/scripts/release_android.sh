#!/usr/bin/env bash
# Build prod AAB + upload to Play (internal/draft by default).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

"$SCRIPT_DIR/build_prod.sh"

mkdir -p "$MOBILE_ROOT/release_artifacts"
AAB_SRC="$MOBILE_ROOT/build/app/outputs/bundle/prodRelease/app-prod-release.aab"
AAB_DST="$MOBILE_ROOT/release_artifacts/app-prod-release.aab"
cp -f "$AAB_SRC" "$AAB_DST"

"$SCRIPT_DIR/upload_android.sh" "$AAB_DST"
