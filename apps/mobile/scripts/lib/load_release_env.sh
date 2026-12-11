#!/usr/bin/env bash
# Loads ~/.config/oga-release/env if present (Play + App Store Connect secrets).
# shellcheck disable=SC1090

RELEASE_ENV="${OGA_RELEASE_ENV:-$HOME/.config/oga-release/env}"

if [[ -f "$RELEASE_ENV" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$RELEASE_ENV"
  set +a
else
  echo "Warning: missing $RELEASE_ENV (copy from env.example and fill keys)." >&2
fi
