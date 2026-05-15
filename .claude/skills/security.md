# Security conventions — EmailAutomation Flutter app

Threat model: device theft, malicious apps reading shared storage, network MITM, OAuth scope creep, supply-chain.

## OAuth scopes — minimum viable
Allowed: `openid`, `email`, `profile`, `https://www.googleapis.com/auth/drive.file`, `https://www.googleapis.com/auth/gmail.send`.

Forbidden: `drive`, `drive.readonly`, any `gmail` scope other than `gmail.send`.

## Token storage
- **Access token, refresh token, id_token**: `flutter_secure_storage` — Keychain on iOS, EncryptedSharedPreferences (AES-256) on Android with `KeyCipherAlgorithm.RSA_ECB_PKCS1Padding` + `StorageCipherAlgorithm.AES_GCM_NoPadding`.
- Never `SharedPreferences`. Never plain files. Never log tokens.
- Single accessor: `lib/core/auth/token_store.dart`. All other code asks `AuthRepository.currentToken()`.
- On app background, do NOT clear tokens (UX). On explicit sign-out, clear EVERY key + revoke at Google.

## Network
- `dio` with a single `Interceptor` that:
  - Adds `Authorization: Bearer ...`
  - Refreshes on 401 once, then re-throws
  - Forces HTTPS — assertion on URL
  - Whitelists hosts: `googleapis.com`, `oauth2.googleapis.com`, `accounts.google.com`. Other hosts throw.
- TLS: minimum TLS 1.2. iOS App Transport Security default (no exceptions). Android `network_security_config.xml` blocks cleartext.
- Certificate pinning: deferred to v1.1 (use `dio_certificate_pinning`). Documented in roadmap.

## Android specifics
- `android:allowBackup="false"` (prevents adb backup of secure storage on rooted devices).
- `android:debuggable` only on debug builds (default).
- ProGuard/R8 enabled for release; rules in `android/app/proguard-rules.pro` keep googleapis + Riverpod codegen classes.
- Min SDK 24 (Android 7.0) — required for modern TLS + `EncryptedSharedPreferences`.

## iOS specifics
- Keychain access group set; entitlements include only what's needed.
- `NSPhotoLibraryUsageDescription` and `NSDocumentsFolderUsageDescription` only if file picking is enabled.
- App Transport Security: no exceptions.

## Input handling
- Email templates use `{{key}}` placeholders. Render via a strict interpolator (`lib/core/template/interpolate.dart`) that only substitutes whitelisted keys. No `Function.apply`, no `dart:mirrors`, no eval.
- HTML email bodies (when enabled later) are sanitized via `html` package allowlist before MIME assembly.
- All Drive-fetched JSON is validated against `schemas/*.schema.json` (codegen via `json_serializable`) before use. Reject + surface error if schema fails.

## Logging
- `logger` package, level `WARNING+` in release builds.
- Never log tokens, full email bodies, attachment bytes, or recipient addresses (only sha256 hash first 8 chars).
- Crash reporting (Crashlytics/Sentry, optional, opt-in) strips PII via beforeSend hook.

## Drive write safety
- ETag / `If-Match` for `profiles_index.json` and `sent_emails.json` writes. Same merge-on-412 strategy as the extension (see `drive-client.md`).
- Drive client refuses to delete files outside the configured `EmailAutomation/` root. Path containment check.

## Dependency hygiene
- `pubspec.lock` committed.
- CI: `dart pub outdated --mode=null-safety` + `flutter pub deps --no-dev | grep -i deprecated` warning.
- Renovate watches pubspec.

## Build integrity
- Release APK signed with v2 + v3 signing schemes. Keystore in `~/.gradle/keystores/`, password in env (CI) or local props (`key.properties` gitignored).
- GitHub Action verifies signature post-build.
- Release notes include checksum (`shasum -a 256 app-release.apk`).

## Sign-out flow
`AuthRepository.signOut()`:
1. Revoke at Google: `POST https://oauth2.googleapis.com/revoke?token=$accessToken`.
2. `googleSignIn.disconnect()` (revokes all consents on device).
3. `tokenStore.clearAll()`.
4. Invalidate all Riverpod providers depending on auth (`ref.invalidate(authStateProvider)`).
5. Navigate to login screen.

## What to do if compromise suspected
Documented in README "Security" section: revoke at https://myaccount.google.com/permissions, uninstall app, reinstall.
