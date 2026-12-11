---
name: oga-mobile-release
description: >-
  Build and upload Oga Flutter prod releases to Google Play (AAB, internal/draft)
  and App Store Connect / TestFlight (IPA) via Fastlane scripts. Use when the user
  asks to release, ship, publish, upload, or cut a build for Android, iOS, Play,
  TestFlight, both stores, or dual-store release.
---

# Oga mobile dual-store release

Working dir: `apps/mobile`. Secrets live **outside** the repo at `~/.config/oga-release/`.

## Preconditions (run first)

```bash
test -f ~/.config/oga-release/env
test -f ~/.config/oga-release/play/service-account.json
test -f "$(grep '^ASC_KEY_FILEPATH=' ~/.config/oga-release/env | cut -d= -f2-)"
which fastlane flutter
```

If anything fails, stop and fix credentials (see [credentials.md](credentials.md)). Do **not** invent keys or commit secrets.

## Checklist

Copy and track:

```
Release progress:
- [ ] Confirm scope (android | ios | both)
- [ ] Bump version in pubspec.yaml if needed
- [ ] Android: build AAB + upload
- [ ] iOS: build IPA + upload TestFlight
- [ ] Report artifact paths + store destinations
```

Default when user says “release a ambos”: **both**, Play track `internal` draft + TestFlight (no App Store review, no Play production promote unless asked).

## 1) Version

`apps/mobile/pubspec.yaml` → `version: X.Y.Z+BUILD`

- `+BUILD` = Android `versionCode` / iOS build number — must be **new** every Play upload.
- If Play returns `Version code N has already been used`, bump `+N` → `+(N+1)`, rebuild, retry.

## 2) Android (Play)

```bash
cd apps/mobile
./scripts/release_android.sh
# or, if AAB already built:
./scripts/upload_android.sh "$(pwd)/release_artifacts/app-prod-release.aab"
```

- Output: `release_artifacts/app-prod-release.aab`
- Destination: Play track `PLAY_TRACK` (default `internal`), `release_status: draft`
- Pass **absolute** AAB path (script also resolves relatives)

Needs Smart Mode approval for the upload step when automation asks.

## 3) iOS (TestFlight)

```bash
cd apps/mobile
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
./scripts/release_ios.sh
# or, if IPA already built:
./scripts/upload_ios.sh path/to.ipa
```

- Output: IPA under `release_artifacts/` (copied from `build/ios/ipa/`)
- Destination: TestFlight (`skip_waiting_for_build_processing`, not external distribute)

### iOS blockers (common)

| Symptom | Fix |
|---------|-----|
| CocoaPods encoding | `export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` |
| Missing Distribution cert / App Store profile | Create in Apple Developer / Xcode; Flutter archive needs App Store provisioning |
| PLA / agreements | Accept in App Store Connect / Developer |
| No devices for development profiles | Use Distribution + App Store profile, not Development |

Do not loop on signing failures — report the exact error and what cert/profile is missing.

## 4) Report back

One short summary:

- Version (`X.Y.Z+BUILD`)
- Android: uploaded / failed + track
- iOS: uploaded / blocked + reason
- Paths of AAB/IPA

## Rules

- Prefer existing scripts under `apps/mobile/scripts/` over ad-hoc fastlane commands.
- Never commit `~/.config/oga-release/`, `*.p8`, Play JSON keys, or `google-services` secrets.
- Never promote Play → production or submit App Store review unless the user explicitly asks.
- RevenueCat prod keys: sourced automatically from `config/prod/revenuecat.keys.sh` if present (`BILLING_LIVE=true` by default).
- Disk space / pod install can fail builds — free space or re-run `pod install` in `ios/`.

## Scripts map

| Script | Role |
|--------|------|
| `scripts/release_android.sh` | build AAB + upload |
| `scripts/upload_android.sh` | upload existing AAB |
| `scripts/build_prod.sh` | AAB only |
| `scripts/release_ios.sh` | build IPA + TestFlight |
| `scripts/upload_ios.sh` | upload existing IPA |
| `scripts/build_ios.sh` | IPA only |
| `scripts/lib/load_release_env.sh` | loads `~/.config/oga-release/env` |

Fastlane: `android/fastlane` (`upload_aab`), `ios/fastlane` (`upload_testflight`).
