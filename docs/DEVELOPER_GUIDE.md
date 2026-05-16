# EmailAutomation — Developer Guide

> NOTE: If a referenced file path no longer exists, refresh this doc.

How to bring the project up locally and contribute.

## Repos
- **This repo** — Flutter app (Dart). Owns auth + profile CRUD + dashboard + history.
- **Companion** — `../email-automation-extension`. Chrome MV3 extension (TypeScript). Owns page injection + Gmail send.

Both share Google Drive as backend and write byte-compatible JSON. Schemas live in `schemas/` of this repo and are mirrored to the extension.

## Tech stack
| Layer | Library |
|---|---|
| Runtime | Flutter 3.38+, Dart 3.5+ |
| State | `flutter_riverpod` 2.x + `riverpod_generator` |
| Routing | `go_router` 14.x |
| Auth/API | `google_sign_in`, `googleapis` (drive_v3, gmail_v1), `dio` |
| Storage | `flutter_secure_storage`, `shared_preferences`, `path_provider` |
| Async | `rxdart` |
| Background | `workmanager` (Android), BGProcessingTask (iOS) |
| Mail | `enough_mail` (MIME) |
| UI | `dynamic_color`, `google_fonts`, Material 3 |
| Files | `file_picker`, `url_launcher`, `package_info_plus` |
| Test | `flutter_test`, `mocktail`, `integration_test` |
| Lint | `very_good_analysis` |

## Local setup

```bash
# 1. Flutter toolchain
flutter --version            # require 3.38+
flutter doctor               # resolve all reds

# 2. Get deps + codegen
flutter pub get
dart run build_runner watch -d

# 3. Run
flutter run -d <device>
```

### Google Cloud OAuth setup
1. Create a project at [console.cloud.google.com](https://console.cloud.google.com)
2. Enable **Google Drive API** + **Gmail API**
3. **OAuth consent screen** → External → add `drive.file`, `gmail.send`, `openid`, `email`, `profile` scopes
4. **Credentials** → Create OAuth client ID:
   - Type: **Android**
   - Package: `com.ratnakar.emailautomation` (see `android/app/build.gradle`)
   - SHA-1: run `cd android && ./gradlew signingReport` — copy debug + release SHA-1
5. iOS: requires Apple Dev account ($99/yr). Add an iOS OAuth client with bundle id from `ios/Runner/Info.plist`.

## Branch + commit conventions
- Trunk: `develop`. Release tags off develop: `vX.Y.Z`.
- Feature branches: `feat/<scope>`, `fix/<scope>`, `docs/<scope>`, `chore/<scope>`.
- Commit format: `type(scope): summary` (e.g., `feat(profiles): add icon picker`).
- See `CONTRIBUTING.md` once it lands.

## Test policy
- **Scope:** main functionality only. No widget/golden tests for normal rendering.
- **What we DO test:** notifiers, repositories, pure functions (stats, MIME, interpolation), Drive ETag conflict path, sign-in/sign-out happy + error paths.
- **Coverage gate:** `≥85%` on `lib/core/**`. Enforced in CI.

```bash
flutter analyze              # lint must be clean
flutter test                 # unit + widget
flutter test --coverage
genhtml coverage/lcov.info -o coverage/html
flutter test integration_test  # device required
```

## Release build (signed, obfuscated, split-ABI)

```bash
flutter build apk --release \
  --split-per-abi \
  --obfuscate \
  --split-debug-info=/tmp/symbols
```

Outputs: `build/app/outputs/flutter-apk/app-{arm64-v8a,armeabi-v7a,x86_64}-release.apk`.
Keep `/tmp/symbols` per-version — required to deobfuscate stack traces.

## CI/CD
- **Push any branch:** `flutter analyze` + `flutter test`
- **Push to `develop`:** build debug APK → attached to rolling [develop prerelease](../../releases/tag/develop)
- **Tag `vX.Y.Z`:** signed split-ABI APKs + AAB → GitHub Release + Play Store internal track upload

Workflow files: `.github/workflows/`. Skill reference: `.claude/skills/release-flow.md`.

## Project conventions (recap of `CLAUDE.md`)
- No comments unless the WHY is non-obvious
- No widget > 150 lines — extract subwidgets
- No `setState` for app data; only local UI state
- All theme via tokens; no hardcoded colors
- Widgets never import `googleapis` directly — go through repos

## Where to look first
| Task | Start here |
|---|---|
| Add a screen | `lib/features/<area>/` + `lib/app.dart` (router) |
| Touch Drive | `lib/core/drive/`, `.claude/skills/drive-client.md` |
| Touch Gmail | `lib/core/gmail/`, `.claude/skills/gmail-sender.md` |
| Add a Riverpod provider | `.claude/skills/riverpod-patterns.md` |
| Change UI tokens | `lib/core/theme/`, `.claude/skills/ui-ux-design.md` |

---
_Last reviewed: 2026-05-16_
