#!/usr/bin/env bash
# Sube un AAB ya generado a Google Play (track default: internal, status: draft).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load_release_env.sh
source "$SCRIPT_DIR/lib/load_release_env.sh"

AAB_PATH="${1:-${PLAY_AAB_PATH:-$MOBILE_ROOT/release_artifacts/app-prod-release.aab}}"
TRACK="${PLAY_TRACK:-internal}"

# Resolve relative paths so Fastlane (cwd=android/) still finds the AAB.
if [[ "$AAB_PATH" != /* ]]; then
  AAB_PATH="$(cd "$(dirname "$AAB_PATH")" && pwd)/$(basename "$AAB_PATH")"
fi

if [[ ! -f "$AAB_PATH" ]]; then
  echo "AAB not found: $AAB_PATH" >&2
  echo "Build first: ./scripts/build_prod.sh && mkdir -p release_artifacts && cp build/app/outputs/bundle/prodRelease/app-prod-release.aab release_artifacts/" >&2
  exit 1
fi

if [[ -z "${PLAY_JSON_KEY:-}" || ! -f "${PLAY_JSON_KEY}" ]]; then
  echo "Set PLAY_JSON_KEY in ~/.config/oga-release/env to your service-account JSON." >&2
  exit 1
fi

export PLAY_AAB_PATH="$AAB_PATH"
export PLAY_TRACK="$TRACK"

echo "Uploading $AAB_PATH → Play track=$TRACK (draft)..."
cd "$MOBILE_ROOT/android"
exec fastlane android upload_aab aab:"$AAB_PATH" track:"$TRACK"
