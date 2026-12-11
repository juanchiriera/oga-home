#!/usr/bin/env bash
# Sube un IPA ya generado a TestFlight (App Store Connect API key).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/load_release_env.sh
source "$SCRIPT_DIR/lib/load_release_env.sh"

IPA_PATH="${1:-${ASC_IPA_PATH:-}}"
if [[ -z "$IPA_PATH" ]]; then
  # Flutter default export location
  CANDIDATE="$(ls -1t "$MOBILE_ROOT"/build/ios/ipa/*.ipa 2>/dev/null | head -1 || true)"
  IPA_PATH="${CANDIDATE:-$MOBILE_ROOT/release_artifacts/oga.ipa}"
fi

if [[ ! -f "$IPA_PATH" ]]; then
  echo "IPA not found: $IPA_PATH" >&2
  echo "Build first: ./scripts/build_ios.sh" >&2
  exit 1
fi

for var in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_FILEPATH; do
  if [[ -z "${!var:-}" ]]; then
    echo "Set $var in ~/.config/oga-release/env" >&2
    exit 1
  fi
done
if [[ ! -f "$ASC_KEY_FILEPATH" ]]; then
  echo "ASC key file not found: $ASC_KEY_FILEPATH" >&2
  exit 1
fi

export ASC_IPA_PATH="$IPA_PATH"

echo "Uploading $IPA_PATH → TestFlight..."
cd "$MOBILE_ROOT/ios"
exec fastlane ios upload_testflight ipa:"$IPA_PATH"
