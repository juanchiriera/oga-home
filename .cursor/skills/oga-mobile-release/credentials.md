# Release credentials (local)

All secrets under `~/.config/oga-release/` (not in git).

## Layout

| Path | Purpose |
|------|---------|
| `env` | `PLAY_*` + `ASC_*` vars (from `env.example`) |
| `play/service-account.json` | Google Play service account key |
| `asc/AuthKey_*.p8` | App Store Connect API key |

Template: copy keys from `~/.config/oga-release/env.example` if `env` is missing. Longer human README: `~/.config/oga-release/README.md`.

## Required env

```bash
PLAY_JSON_KEY=.../play/service-account.json
PLAY_PACKAGE_NAME=ar.craftr.oga
PLAY_TRACK=internal

ASC_KEY_ID=...
ASC_ISSUER_ID=...
ASC_KEY_FILEPATH=.../asc/AuthKey_....p8
ASC_BUNDLE_ID=ar.craftr.oga
ASC_TEAM_ID=YCPZ852RYZ
```

Override env file path with `OGA_RELEASE_ENV` if needed.

## Play SA checklist

1. GCP project `oga-home` → service account + JSON key
2. Enable **Google Play Android Developer API**
3. Play Console → Users and permissions → invite SA email with app release permissions for `ar.craftr.oga`
4. SA must show **Activo** before Fastlane upload works

## ASC checklist

1. App Store Connect → Users and Access → Integrations → App Store Connect API
2. Key role: App Manager (Gestor de apps) or higher
3. Save Issuer ID, Key ID, and downloaded `.p8`

## Do not

- Put JSON / `.p8` inside the repo
- Recreate keys unless lost — reuse existing local files when present
