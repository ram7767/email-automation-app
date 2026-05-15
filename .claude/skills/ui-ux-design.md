# UI/UX design system — EmailAutomation Flutter app

Material 3 base, customized via a single `AppTheme`. Tokens live in `lib/core/theme/`.

## Tokens (lib/core/theme/tokens.dart)
```dart
class AppColors {
  static const bg          = Color(0xFF0B0F19);
  static const surface     = Color(0xFF131825);
  static const surface2    = Color(0xFF1B2030);
  static const border      = Color(0xFF262C3D);
  static const text        = Color(0xFFE6E9F0);
  static const textMuted   = Color(0xFF9AA3B2);
  static const primary     = Color(0xFF6366F1);
  static const primaryHover= Color(0xFF4F46E5);
  static const success     = Color(0xFF10B981);
  static const warning     = Color(0xFFF59E0B);
  static const danger      = Color(0xFFEF4444);
  static const focusRing   = Color(0xFF818CF8);
}

class AppRadius { static const sm = 6.0, md = 10.0, lg = 14.0; }
class AppSpace  { static const x1=4.0,x2=8.0,x3=12.0,x4=16.0,x6=24.0,x8=32.0; }
class AppMotion { static const fast = Duration(milliseconds:120), mid = Duration(milliseconds:220); }
```

Light theme mirrors with inverted bg/surface/text. System default; user override stored in shared_preferences.

## Typography
Use `google_fonts` Inter as the base. Scale:
| Style | Size / Line | Use |
|---|---|---|
| displayLarge | 32 / 40 | onboarding hero |
| headlineMedium | 24 / 32 | screen titles |
| titleLarge | 20 / 28 | card titles |
| titleMedium | 16 / 24 | list item titles |
| bodyLarge | 14 / 20 | default body |
| bodyMedium | 13 / 18 | secondary text |
| labelLarge | 13 / 16 | buttons |
| labelSmall | 11 / 14 | badges |

## Components — always reach for these first
- `AppButton` — `primary`, `ghost`, `danger` variants; built-in loading state with `CircularProgressIndicator.adaptive` swap.
- `AppCard` — surface bg, `AppRadius.lg`, padding `AppSpace.x4`.
- `AppTextField` — bonded to `flutter_form_builder` for validation.
- `AppEmptyState` — illustration + title + body + primary action.
- `AppErrorState` — icon + message + retry callback.
- `AppLoadingState` — skeleton, never a bare spinner.
- `AppToast` (via `another_flushbar` or `fluttertoast`) — top, auto-dismiss 4s.

Never use raw `ElevatedButton`, `Card`, `TextField`, `AlertDialog`. Wrap them.

## Four states for every list/data view
1. Loading → skeleton placeholder rows.
2. Empty → `AppEmptyState` with action.
3. Error → `AppErrorState` with retry.
4. Loaded → real content.

`AsyncValue.when(loading:, error:, data:)` from Riverpod maps directly onto this. Use the helper `lib/core/widgets/async_view.dart` to enforce the pattern.

## Accessibility
- `Semantics` wrappers on icon buttons (`label:`).
- TextScale: tested at 0.8×, 1.0×, 1.3×, 1.5× — no clipped text. Use `Flexible`/`Wrap`, never fixed-height containers around text.
- Contrast: tokens above pre-verified ≥ 4.5:1 body, ≥ 3:1 UI.
- TalkBack/VoiceOver: meaningful labels on all `IconButton`, `Tooltip` on icons.
- Focus rings on physical keyboard nav (web/desktop builds): `Focus` widget + `FocusableActionDetector`.

## Motion
- Use `AnimatedSwitcher` for state transitions (loading → loaded), `AppMotion.mid`.
- Page transitions via `GoRouter` `CustomTransitionPage` — fade + 4px slide.
- Respect reduced motion: read `MediaQuery.disableAnimations` and degrade to instant transitions.

## Copy guidelines
Same as extension: sentence case, no "!", no "please". Empty states action-oriented. Errors name what failed and what to do.

## Don'ts
- ❌ `showDialog(SnackBar/AlertDialog)` directly — use `AppToast` / `AppDialog`.
- ❌ Hardcoded colors / sizes outside tokens.
- ❌ `Text("Loading…")` — use skeletons.
- ❌ `setState` in stateful widgets for app data — use Riverpod (see riverpod-patterns.md).
