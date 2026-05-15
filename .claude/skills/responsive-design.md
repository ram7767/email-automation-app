# Responsive design — EmailAutomation Flutter app

Targets: phones (primary), tablets, foldables. Web/desktop builds work but are not first-class.

## Breakpoints (Material 3 window size classes)
| Class | Width range | Layout |
|---|---|---|
| compact | < 600 | Single column, `NavigationBar` (bottom) |
| medium | 600–839 | 2-column where useful, `NavigationRail` (left) |
| expanded | 840–1199 | 2-column + side panel, `NavigationRail` extended |
| large | 1200–1599 | 3-pane (nav + list + detail) |
| extraLarge | ≥ 1600 | content max-width capped at 1200 centered |

Implement via `lib/core/responsive/breakpoints.dart` exposing `WindowSize.of(context)` and an `AdaptiveScaffold` wrapper.

## Adaptive widgets — always reach for these
- `AdaptiveScaffold` (custom, wraps `flutter_adaptive_scaffold`) — picks NavigationBar vs NavigationRail vs PermanentDrawer.
- `AdaptiveLayout` — detail/list switching for medium+.
- `ResponsiveGrid` — auto column count (`(width / 320).floor().clamp(1, 4)`).

## Implementation rules
- Use `LayoutBuilder` over `MediaQuery` whenever a widget should adapt to its parent (not the screen).
- Wrap horizontally-scrolling content in `SingleChildScrollView(scrollDirection: Axis.horizontal)` with explicit padding — never let RenderFlex overflow.
- All `Row`s with text use `Expanded` / `Flexible` to avoid right-side overflow.
- `SafeArea` on every top-level scaffold body.
- Forms use `FormBuilder` + `LayoutBuilder`: 1 column compact, 2 columns ≥ medium.

## Orientation
- Lock to portrait on phones (we don't have a useful landscape layout for forms).
- Allow all orientations on tablets/foldables.
- Configure in `main.dart` based on device type (use `device_info_plus`).

## Density
- Use `VisualDensity.adaptivePlatformDensity` on Material theme — gives us correct desktop density automatically when run on web/macOS.

## Touch targets
Minimum `48×48` per Material guidelines. `IconButton` defaults satisfy this. Custom tappables wrapped in `InkWell` with `splashRadius >= 24`.

## Text scaling
Tested at `MediaQuery.textScaleFactor` 0.85 / 1.0 / 1.3 / 1.5 / 2.0. No fixed-height containers around text. Use `FittedBox` only as a last resort (it scales the whole widget — usually you want `maxLines + ellipsis` instead).

## Foldables
- Use `dual_screen` package's `MediaQuery.displayFeatures` to detect hinge.
- For 2-pane layouts on foldables, place the divider at the hinge.

## Testing checklist (per PR)
- [ ] iPhone SE (375×667), iPhone 15 Pro (393×852), Pixel 8 (412×915), iPad Mini (744×1133), iPad Pro 13" (1024×1366)
- [ ] Portrait + landscape (where allowed)
- [ ] Text scale 1.0 + 1.5
- [ ] Light + dark theme
- [ ] No `RenderFlex overflow` warnings in console
