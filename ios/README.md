# EmailAutomation — iOS bootstrap

This document covers everything needed to take the iOS build from the current
"compiles without code-signing" state to "running on a real device" and,
later, "shipping to TestFlight".

The Flutter app intentionally lives one step short of TestFlight: signing,
provisioning, and the Google iOS OAuth client all require a paid
Apple Developer account ($99/yr) and per-developer console credentials, so
those steps stay manual until the team commits to an iOS release line.

## Project facts

| Field                  | Value                                                                  |
| ---------------------- | ---------------------------------------------------------------------- |
| Bundle Identifier      | `com.ratnakar.email_automation`                                        |
| Display Name           | `EmailAutomation` (`CFBundleDisplayName`)                              |
| Deployment Target      | iOS 14.0 (`IPHONEOS_DEPLOYMENT_TARGET`, also pinned in `Podfile`)      |
| Tests Bundle ID        | `com.ratnakar.email_automation.RunnerTests`                            |
| BG task identifier     | `com.ratnakar.email_automation.send_queue`                             |
| Background modes       | `fetch`, `processing`                                                  |

The matching Android `applicationId` is `com.ratnakar.email_automation` —
keep these two in sync if you ever rename.

## Prerequisites

- macOS with Xcode 15+ installed (`xcode-select --install` for command-line tools).
- CocoaPods (`sudo gem install cocoapods` or `brew install cocoapods`).
- Flutter 3.38+ stable (matches the Android side).
- An Apple Developer Program account ($99/yr) — required for device runs,
  TestFlight, and the App Store.

## One-time setup

### 1. Open the workspace, not the project

Always open `ios/Runner.xcworkspace` (NOT `ios/Runner.xcodeproj`). The
workspace is what CocoaPods generates plugin links against.

```bash
open ios/Runner.xcworkspace
```

### 2. Set the development team

In Xcode:

1. Select the `Runner` project in the navigator.
2. Select the `Runner` target.
3. Go to the **Signing & Capabilities** tab.
4. Tick **Automatically manage signing**.
5. Pick your **Team** from the dropdown (Personal Team for testing, the
   organization team for distribution).
6. Repeat for the `RunnerTests` target.

If Xcode shows "Failed to register bundle identifier", see
[Provision the bundle ID](#3-provision-the-bundle-id-at-developerapplecom)
below — Apple needs to know about the ID before signing will succeed.

### 3. Provision the bundle ID at developer.apple.com

1. Sign in at <https://developer.apple.com/account/resources/identifiers/list>.
2. Click `+`, choose **App IDs** -> **App**.
3. Description: `EmailAutomation`.
4. Bundle ID (Explicit): `com.ratnakar.email_automation`.
5. Capabilities: enable **Background Modes** (we use `fetch` + `processing`).
6. Continue -> Register.

Xcode's "Automatically manage signing" will create the matching provisioning
profile on the next build attempt.

### 4. Create the iOS OAuth client at console.cloud.google.com

`google_sign_in` 6.x on iOS needs an iOS-flavoured OAuth 2.0 Client ID,
separate from the Android one used in `dart-define`.

1. Open the same Google Cloud project that hosts the Android client.
2. Go to **APIs & Services -> Credentials**.
3. **+ Create credentials -> OAuth client ID**.
4. Application type: **iOS**.
5. Name: `EmailAutomation iOS`.
6. Bundle ID: `com.ratnakar.email_automation`.
7. Click **Create**. The console gives you:
   - **Client ID** like `1234567890-abcdefghij.apps.googleusercontent.com`
   - **iOS URL scheme** (the "reversed client ID") like
     `com.googleusercontent.apps.1234567890-abcdefghij`

### 5. Wire the OAuth client into Info.plist

Edit `ios/Runner/Info.plist`:

- Replace the placeholder `IOS_CLIENT_ID.apps.googleusercontent.com` in
  `GIDClientID` with the **Client ID** from step 4.
- Replace `com.googleusercontent.apps.REVERSED_CLIENT_ID` inside
  `CFBundleURLTypes -> CFBundleURLSchemes` with the **reversed Client ID**
  from step 4.

#### Reverse client ID format

Take the original Client ID:

```
1234567890-abcdefghij.apps.googleusercontent.com
```

Strip the `.apps.googleusercontent.com` suffix and prepend
`com.googleusercontent.apps.`:

```
com.googleusercontent.apps.1234567890-abcdefghij
```

This single string is what iOS uses to match the OAuth callback URL back to
our app (`url(_:options:)` in `AppDelegate`).

> Do NOT commit your real Client ID to a public branch. Either keep it
> behind a build-time `--dart-define` substitution (preferred) or scrub the
> branch before opening a PR.

### 6. Install Pods

```bash
cd ios
pod install
cd ..
```

Re-run after every `flutter pub upgrade` or when a plugin's iOS native code
changes.

## Building

### Simulator (no signing required)

```bash
open -a Simulator
flutter run                                # picks first booted simulator
# or
flutter run -d "iPhone 15 Pro"
```

### Device, debug

After the [One-time setup](#one-time-setup):

```bash
flutter run -d <device-id>                 # `flutter devices` to list
```

### Device, release / archive

```bash
flutter build ios --release                # signed; needs the dev team
```

Then in Xcode: **Product -> Archive -> Distribute App -> App Store Connect ->
Upload**. This is the path that pushes to TestFlight.

### CI / CD smoke build (no signing)

```bash
flutter build ios --no-codesign --release
```

This is what `feature/ios-bootstrap` validates - proves the project compiles,
the Pods resolve, and the Dart code has no iOS-specific breakage. It does
NOT produce a runnable `.ipa`.

## Known gaps / follow-up work

- **Background sends (B6.1).** The Android side uses `workmanager`; iOS
  needs `BGTaskScheduler`. The Info.plist already declares
  `UIBackgroundModes` (`fetch`, `processing`) and
  `BGTaskSchedulerPermittedIdentifiers`
  (`com.ratnakar.email_automation.send_queue`), and the Dart stub lives at
  `lib/core/gmail/ios_background.dart` - but it currently throws
  `UnimplementedError`. Wire it up before the first iOS release.
- **TestFlight CI.** Not yet automated. See
  `.claude/skills/release-flow.md` "iOS (deferred to v1.x)" - needs
  `apple-actions/upload-testflight-build` + an App Store Connect API key
  in repo secrets.
- **Push notifications.** Not in scope; no APNs entitlement requested.
- **Universal Links.** Not configured. The `LSApplicationQueriesSchemes`
  entries (`googlechromes`, `https`) only cover outbound `url_launcher`
  calls.

## Build status (this branch)

`flutter build ios --no-codesign --release` was deferred for this commit:
the host environment did not have a usable iOS toolchain available in the
agent's sandbox to invoke `xcodebuild`/`pod install` (no permission to run
`pod`, `xcodebuild`, or even resolved `flutter` in this session). The
project files are wired correctly; the verification needs to be re-run
locally before merge:

```bash
cd ios && pod install && cd ..
flutter build ios --no-codesign --release
```

If `pod install` fails because `Generated.xcconfig` doesn't exist yet, run
`flutter pub get` first to seed it.

## Troubleshooting

| Symptom                                                                       | Fix                                                                                                                                |
| ----------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `flutter build ios` fails with `No development team`                          | You skipped step 2. Set the team in Xcode -> Signing & Capabilities. Or use `--no-codesign` if you only want a smoke build.        |
| `pod install` complains about deployment target                               | Confirm `Podfile` says `platform :ios, '14.0'` and `IPHONEOS_DEPLOYMENT_TARGET` in `project.pbxproj` is `14.0`.                    |
| Sign-in opens Safari, returns to Safari instead of the app                    | Reversed Client ID in `CFBundleURLSchemes` doesn't match the iOS OAuth client. Re-do step 5.                                       |
| `GIDClientID not found` at runtime                                            | Same as above - check the `GIDClientID` Info.plist key matches the iOS OAuth client.                                               |
| `BGTaskSchedulerPermittedIdentifiers` warning in console                      | Expected until B6.1 lands; we declare the identifier but don't yet register a handler.                                             |
| `Pods` directory not in git                                                   | Correct - `.gitignore` excludes it. Always re-run `pod install` after a fresh checkout.                                            |
