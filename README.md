# EmailAutomation — Flutter App

Mobile companion to the [EmailAutomation Chrome extension](../email-automation-extension). Manage your job-application profiles, resumes, and templates from your phone; track sends; install the browser extension with one tap.

## Status
🚧 Phase B0 (foundations) complete. See `CLAUDE.md` for the phase plan.

## Documentation
- [`docs/FLOW.md`](docs/FLOW.md) — end-to-end flows (sign-in, profiles, send, dashboard, sign-out) with sequence diagrams
- [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) — install + use the app and extension (for end users)
- [`docs/DEVELOPER_GUIDE.md`](docs/DEVELOPER_GUIDE.md) — local setup, OAuth, test policy, release build
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — two-app design, Drive layout, Riverpod taxonomy, security boundary

## Install

### From GitHub Releases
1. Download the APK matching your device ABI from [Releases](../../releases) (`arm64-v8a` for most modern phones).
2. On Android: Settings → enable "Install from unknown sources" for your file manager → tap the APK.

### From Play Store
Internal track first (invite-only). Public release post-MVP.

## Permissions — what we ask for and why
- **Google Sign-In** (`google_sign_in`) — identify you, get an OAuth token for Drive and Gmail
- **Internet** — talk to Google APIs
- **Storage / file picker** — let you upload resume PDFs to Drive (no app-managed storage on your device beyond a small encrypted credential store)

OAuth scopes:
- `openid`, `email`, `profile`
- `drive.file` — only files this app creates
- `gmail.send` — send job-application emails on your behalf

## Develop
```bash
flutter pub get
dart run build_runner watch -d   # codegen for Riverpod, JSON
flutter run -d <device>
flutter test
```

## Required setup before first run
1. Create an OAuth client (type: Android) in [Google Cloud Console](https://console.cloud.google.com) using your debug + release SHA-1 (`./gradlew signingReport`).
2. For release builds, place the keystore at `android/app/upload-keystore.jks` and create `android/key.properties` (gitignored).

## Releases
- Push to `develop` → signed APK attached to the rolling [develop release](../../releases/tag/develop).
- Tag `vX.Y.Z` → split-ABI APKs + AAB published to GitHub Release AND uploaded to Play Store internal track.

## License
MIT (TODO: confirm).
