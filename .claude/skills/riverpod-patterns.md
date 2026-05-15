# Riverpod patterns — EmailAutomation Flutter app

Detailed conventions specific to Riverpod 2.x. See also `reactive-patterns.md` for the higher-level reactive philosophy.

## Code generation
- Use `riverpod_generator` + `riverpod_annotation` everywhere.
- Build runner: `dart run build_runner watch -d` during dev.
- Generated files committed (`*.g.dart`) — easier code review.

## Provider naming
- Notifier classes: PascalCase ending in domain noun: `Profiles`, `SendQueue`, `AuthSession`.
- Generated providers: `profilesProvider`, `sendQueueProvider`, etc. Always end in `Provider`.

## Provider scope
- App-level singletons (services): `keepAlive: true`.
- Screen-scoped state: default (autoDispose). Use `ref.keepAlive()` inside `build()` only with a clear reason.
- Family providers: prefer record params over multiple positional args, e.g. `categoriesByProfile((profileId: id, includeArchived: false))`.

## Composition
Repos depend on clients; notifiers depend on repos. UI depends on notifiers + repos (read), never on clients directly.
```
clients (drive, gmail, auth) ← repos (profiles, sentLog, stats) ← notifiers ← UI
```

## Mutation + invalidation
After a write, prefer `ref.invalidate(otherProvider)` to force a rebuild rather than imperatively pushing the new value. The Drive change-watcher will independently emit too — invalidation just makes the local UI snappier.

## Error handling
- Network errors → wrapped in typed exceptions in the repo layer (`AuthExpired`, `QuotaExceeded`, etc.).
- Notifier exposes via `AsyncValue.error`.
- UI handles via `AppErrorState` widget (see ui-ux-design.md).

## Testing
- Use `ProviderContainer` directly in unit tests (no widget tree needed for repos/notifiers).
- Override services via `overrideWith` in `ProviderScope`/`ProviderContainer`.
- Pump `await container.read(provider.future)` for async; `container.listen(provider, (p,n)=>...)` for streams.

## Common patterns
- "Pull-to-refresh": `onRefresh: () => ref.refresh(provider.future)`.
- "Subscribe and toast on result": `ref.listen<AsyncValue<T>>(...)` inside `build()`.
- "Optimistic update + rollback":
  ```dart
  state = AsyncData(updated);  // optimistic
  try { await write(); } catch (e) {
    state = AsyncData(previous);
    rethrow;
  }
  ```
