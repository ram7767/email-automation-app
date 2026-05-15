# Release flow — EmailAutomation Flutter app

## Branch model
- `main` — only release tags + hotfixes; protected
- `develop` — integration; every push → rolling prerelease APK
- `feat/*` — feature branches → PR into `develop`

## Versioning
SemVer in `pubspec.yaml` `version: x.y.z+build`. Build number auto-set by CI to `${{ github.run_number }}`.

## Continuous flows

### On any push or PR (`.github/workflows/ci.yml`)
- `flutter pub get`
- `dart format --set-exit-if-changed .`
- `flutter analyze` → 0 issues
- `flutter test --coverage` → all pass, coverage ≥ 85% on `lib/core/**`
- `flutter build apk --debug` (smoke; artifact discarded)
Required before merge.

### On push to `develop` (`.github/workflows/develop.yml`)
1. Run CI steps.
2. `flutter build apk --release --split-per-abi` (3 APKs).
3. Sign with release keystore.
4. Compute `DEV_VERSION = $(grep -m1 ^version pubspec.yaml | cut -d ' ' -f2 | cut -d+ -f1)-dev.${{ github.run_number }}`
5. Update (or create) GitHub Release tagged `develop` (rolling, prerelease=true), delete old assets, re-upload all 3 APKs + checksums. Title: `Latest develop build (HEAD: <sha>)`.

So testers always get the freshest APK at `https://github.com/<org>/email-automation-app/releases/tag/develop`.

### On tag `v*` (`.github/workflows/release.yml`)
1. Run CI.
2. `flutter build apk --release --split-per-abi`
3. `flutter build appbundle --release` (for Play Store)
4. Sign all artifacts.
5. `gh release create v$VERSION` with APKs + AAB + SHA256 checksums + notes (latest=true, prerelease=false).
6. **Play Store upload** via `r0adkll/upload-google-play@v1`:
   ```yaml
   - uses: r0adkll/upload-google-play@v1
     with:
       serviceAccountJsonPlainText: ${{ secrets.PLAY_SERVICE_ACCOUNT_JSON }}
       packageName: com.softsuave.email_automation
       releaseFiles: build/app/outputs/bundle/release/app-release.aab
       track: internal           # promote manually to alpha/beta/prod after smoke
       status: completed
   ```
7. Post Play Store internal-track URL as a sticky comment on the release.

## Required CI secrets
| Secret | Purpose |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | base64 of `release.jks` (keep < 1MB) |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | key alias |
| `ANDROID_KEY_PASSWORD` | key password |
| `PLAY_SERVICE_ACCOUNT_JSON` | service account JSON with "Release manager" role on the app in Play Console |
| `GOOGLE_OAUTH_ANDROID_CLIENT_ID` | injected at build time into `--dart-define` |

## First-time Play Console setup (manual)
1. Pay $25 one-time at play.google.com/console.
2. Create the app (`com.softsuave.email_automation`).
3. Manually upload the first AAB to internal track (Play Console requires manual first upload before API uploads work).
4. Create a service account in console.cloud.google.com under the same project, give it "Release manager" in Play Console.
5. Download the JSON key → set as `PLAY_SERVICE_ACCOUNT_JSON` secret.
6. Subsequent releases auto-upload to internal track.

## Tag runbook
```bash
git checkout main && git pull
# update pubspec.yaml version: x.y.z+0  (build is overwritten by CI)
git add pubspec.yaml CHANGELOG.md
git commit -m "release: vX.Y.Z"
git tag vX.Y.Z
git push --follow-tags
```

## Hotfix
1. Branch from `v*` tag → patch → PR → merge to main → tag → release.
2. Cherry-pick onto `develop`.

## iOS (deferred to v1.x)
Add `flutter build ipa` step + `apple-actions/upload-testflight-build` action. Requires Apple Developer Program ($99/yr) + App Store Connect API key.
