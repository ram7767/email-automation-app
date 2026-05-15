# Testing — EmailAutomation Flutter app

Tests are mandatory. CI fails on any commit that:
- Drops `lib/core/**` line coverage below 85%
- Has a failing test
- Has a `flutter analyze` warning

## Stack
- **Unit / repository / notifier tests**: `flutter_test` + `mocktail`
- **Widget tests**: `flutter_test`
- **Golden tests**: `golden_toolkit` (UI regression — every screen has at least one)
- **Integration tests**: `integration_test` package — full sign-in + create profile + send (mocked Gmail) flow
- **Coverage**: built-in `flutter test --coverage` → lcov, gated in CI

## Layout
`test/` mirrors `lib/`:
```
lib/core/auth/auth_repository.dart
test/core/auth/auth_repository_test.dart

lib/features/profiles/presentation/profile_list_screen.dart
test/features/profiles/presentation/profile_list_screen_test.dart
test/features/profiles/presentation/profile_list_screen_golden_test.dart
```

## What MUST have tests
| Area | Type |
|---|---|
| `core/auth/*` | unit — sign-in, refresh, revoke, secure-storage round-trip |
| `core/drive/*` | unit — ETag conflict handling, retry/backoff, path containment, watch-stream emission |
| `core/gmail/*` | unit — MIME assembly, base64url, queue ordering, quota backoff |
| `core/template/interpolate.dart` | unit — whitelist, no eval, unknown placeholders preserved |
| `core/widgets/AsyncView` | widget — renders all 4 AsyncValue states correctly |
| Every screen | widget + golden — light + dark + 1.0/1.5 text scale |
| `features/send/notifier` | unit — happy path, 429 retry, terminal failure, optimistic update + rollback |

## Mocking pattern
```dart
class _MockDriveClient extends Mock implements DriveClient {}

void main() {
  late _MockDriveClient drive;
  setUp(() => drive = _MockDriveClient());

  ProviderContainer makeContainer() => ProviderContainer(overrides: [
    driveClientProvider.overrideWithValue(drive),
  ]);

  test('addProfile calls drive.createProfile and re-reads index', () async {
    when(() => drive.createProfile(any())).thenAnswer((_) async => fakeProfile);
    when(() => drive.readProfileIndex()).thenAnswer((_) async => fakeIndex);

    final c = makeContainer();
    await c.read(profilesProvider.notifier).addProfile('Flutter');

    verify(() => drive.createProfile('Flutter')).called(1);
    verify(() => drive.readProfileIndex()).called(1);
  });
}
```

## Golden tests
- Run on `Linux` runner only in CI (avoids macOS font diffs).
- Generated baseline committed in `test/golden/`.
- `flutter test --update-goldens` to refresh after intentional UI changes.
- Use `loadAppFonts()` from golden_toolkit so Inter renders deterministically.

## Integration tests
`integration_test/app_smoke_test.dart`:
1. Pump app with mocked `GoogleSignIn` + `DriveClient` + `GmailClient`
2. Tap "Sign in with Google" → assert Home appears
3. Tap "+ Profile" → enter "Flutter" → assert it appears in list
4. Tap into profile → tap "+ Category" → "Senior_Developer"
5. Open send sheet → assert template + resume picker shown

Run on a real emulator in CI:
```yaml
- uses: reactivecircus/android-emulator-runner@v2
  with:
    api-level: 34
    arch: x86_64
    script: flutter test integration_test
```

## Conventions
- `group('<unit>')` → one per file. `test('returns X when Y')` — present tense.
- `setUp` per test, not shared mutable state.
- No real network. No real keystore. No real Google Sign-In.
- Test data factories in `test/_helpers/factories.dart`.

## Commands
```
flutter test                           # unit + widget + golden
flutter test --coverage                # writes coverage/lcov.info
flutter test integration_test          # needs emulator/device
flutter test --update-goldens          # refresh golden baselines
```

## Pre-commit
`lefthook` runs:
- `dart format`
- `flutter analyze` on staged files
- `flutter test` on tests touching staged files (via `--name-filter` heuristic — best-effort)

## CI gate
- `flutter analyze` → 0 issues
- `flutter test --coverage` → all pass, coverage ≥ 85% on `lib/core/**`
- Integration test → passes on Android emulator
- Golden tests → no diffs (run `--update-goldens` and commit if intentional)
