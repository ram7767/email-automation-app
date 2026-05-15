# EmailAutomation — Flutter App

Mobile companion to the Chrome extension at `../email-automation-extension`. Both share Google Drive as backend and write byte-compatible `profiles_index.json` / `sent_emails.json`.

## Read these before any feature work

Skills (`.claude/skills/`):
- `ui-ux-design.md` — Material 3 tokens, AppButton/AppCard wrappers, four-states rule
- `security.md` — OAuth scopes, secure storage, network security config
- `reactive-patterns.md` — Riverpod-everywhere philosophy
- `riverpod-patterns.md` — provider taxonomy, codegen, mutation flow
- `responsive-design.md` — breakpoints, AdaptiveScaffold, foldables
- `drive-client.md` — folder layout, watch-stream, ETag conflicts
- `gmail-sender.md` — MIME (enough_mail), WorkManager queue, quota
- `testing.md` — flutter_test, mocktail, integration tests, golden tests
- `release-flow.md` — develop → prerelease APK, tag → Play Store internal

Agents (`.claude/agents/`):
- `flutter-builder` — `flutter analyze` + `flutter test` + `flutter build apk --release`
- `drive-schema-checker` — verifies generated models match schemas/*
- `ui-screenshot-reviewer` — runs golden tests, surfaces diffs

## Canonical-and-exclusive surfaces
This repo OWNS the read-side UX. The Chrome extension does NOT display these — direct users to the mobile app for them:
- **Dashboard** (`features/dashboard`): totals sent, by profile, by category, by week, today vs trailing 7d
- **Sent-mail history** (`features/history`): scrollable, searchable, filterable list of every send (across both clients)
- **Per-profile analytics**: response rate (when added), top-performing templates

Both clients still WRITE to `metadata/sent_emails.json`. Only the app reads + visualizes.

## Tech stack
- **Flutter**: 3.38+ stable. Dart 3.5+
- **State**: `flutter_riverpod` 2.x + `riverpod_generator` (codegen)
- **Routing**: `go_router` 14.x
- **Auth/API**: `google_sign_in` + `googleapis` (drive_v3, gmail_v1) + `dio` (custom http for Drive raw uploads)
- **Storage**: `flutter_secure_storage` (tokens), `shared_preferences` (UI prefs), `path_provider` (resume cache)
- **Async**: `rxdart` for queue stream
- **Background**: `workmanager` (Android), BGProcessingTask (iOS)
- **Tests**: `flutter_test`, `mocktail`, `golden_toolkit`, `integration_test`
- **Lint**: `very_good_analysis`

## Folder layout (feature-first)
```
lib/
  main.dart
  app.dart                    MaterialApp + GoRouter
  core/
    auth/                     token_store, auth_repository, providers
    drive/                    drive_client, profiles_repository, providers
    gmail/                    gmail_client, send_queue, providers
    theme/                    tokens.dart, app_theme.dart
    widgets/                  AppButton, AppCard, AsyncView, AppEmptyState, AppErrorState
    responsive/               breakpoints.dart, adaptive_scaffold.dart
    template/                 interpolate.dart
    state/                    cross-feature providers
  features/
    auth/                     login screen
    profiles/                 list/edit profiles & categories
    send/                     compose & send screen (post-MVP for app)
    dashboard/                stats + recent sends
    settings/                 sign-out, theme, install-extension link
test/                         mirrors lib/ structure
schemas/                      *.schema.json (shared with extension — keep in sync)
```

## Conventions
- No comments unless WHY is non-obvious.
- No widget > 150 lines. Extract subwidgets aggressively.
- No `setState` for app data; only local UI state. Use Riverpod.
- All themes via tokens; no hardcoded colors.
- All API calls through repository layer — widgets never import `googleapis` directly.
- Tests live in `test/` mirroring `lib/`. Every notifier has unit tests; every screen has at least one widget test.

## Getting started
```bash
flutter pub get
dart run build_runner watch -d   # codegen for Riverpod, JSON, Freezed
flutter run -d <device>
flutter test                      # unit + widget
flutter test integration_test     # if device available
```

## Required setup before first run
1. Create OAuth client (type: Android) at console.cloud.google.com using your debug SHA-1 (`./gradlew signingReport`).
2. Place `google-services.json` in `android/app/` (if using Firebase) — currently NOT required.
3. For release: place keystore at `android/app/upload-keystore.jks` and set `key.properties` (gitignored).

## CI/CD
- Push to any branch: `flutter analyze`, `flutter test`
- Push to `develop`: build debug APK → attached to rolling `develop` prerelease
- Tag `v*`: signed release APK + AAB → GitHub Release + Play Store internal track

See `.claude/skills/release-flow.md` and `.github/workflows/`.
