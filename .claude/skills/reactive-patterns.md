# Reactive patterns — EmailAutomation Flutter app

Riverpod 2.x is the only state-management library. No `ChangeNotifier`, no `BLoC`, no `setState` for app data.

## Provider taxonomy
| Use case | Provider type |
|---|---|
| Singleton service (auth, drive client, secure storage) | `Provider` |
| Async one-shot read (read profiles_index.json once) | `FutureProvider` |
| Async + mutations + cache invalidation | `AsyncNotifierProvider` |
| Continuous stream (Drive change-watcher, send-queue) | `StreamProvider` / `StreamNotifierProvider` |
| Parameterized read (categoriesByProfile(name)) | `.family` |
| Auto-dispose when no listeners | `.autoDispose` (default for screen-scoped state) |

## File layout
```
lib/
  core/
    auth/        token_store, auth_repository, providers
    drive/       drive_client, profiles_repository, providers
    gmail/       gmail_client, send_queue, providers
    state/       app_state shared providers
  features/
    profiles/    presentation widgets + per-screen providers
    send/        ...
    dashboard/   ...
```

Code-gen with `riverpod_generator` — annotate with `@riverpod` rather than hand-writing provider declarations:
```dart
@riverpod
Stream<ProfileIndex> profileIndex(ProfileIndexRef ref) =>
    ref.watch(driveClientProvider).watchProfileIndex();
```

## Stream-everywhere policy
Long-lived data (profiles, sent log, stats) is exposed as Streams, not Futures, so the UI updates whenever the Flutter app OR the extension writes to Drive.

`watchProfileIndex()` impl:
1. Emit current value from in-memory cache (instant paint).
2. Subscribe to Drive `changes.watch` (or fallback poll every 60s).
3. On change → re-fetch JSON → emit.
4. Dispose: cancel poll/watch.

## AsyncValue UI pattern
Every consuming widget uses `AsyncValue.when` and ALWAYS handles all 3 cases. Use `lib/core/widgets/async_view.dart`:
```dart
AsyncView<ProfileIndex>(
  value: ref.watch(profileIndexProvider),
  data: (idx) => ProfileList(idx),
  emptyWhen: (idx) => idx.profiles.isEmpty,
  empty: () => AppEmptyState(...),
  // loading + error are defaults from the wrapper
)
```

## Mutations
`AsyncNotifier.method()` pattern:
```dart
@riverpod
class Profiles extends _$Profiles {
  @override
  Future<ProfileIndex> build() => ref.watch(driveClientProvider).readProfileIndex();

  Future<void> addProfile(String name) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await ref.read(driveClientProvider).createProfile(name);
      return ref.read(driveClientProvider).readProfileIndex();
    });
  }
}
```

## Selectors / fine-grained rebuilds
- `ref.watch(provider.select((v) => v.someField))` — only rebuild when that field changes.
- For lists: extract per-item widgets and `select` the item by id, so editing one row doesn't rebuild the whole list.

## Side effects (navigation, toasts) on state change
Use `ref.listen` (NOT `ref.watch`) inside widgets:
```dart
ref.listen<AsyncValue<void>>(sendEmailProvider, (prev, next) {
  next.whenOrNull(
    data: (_) => AppToast.success('Sent'),
    error: (e,_) => AppToast.error('Send failed: $e'),
  );
});
```

## Don'ts
- ❌ `setState` in `StatefulWidget` for app data (only for genuinely-local UI state like dropdown open/closed).
- ❌ `Provider.of` — always use `ref.watch` / `ref.read`.
- ❌ `ref.read` inside `build()` — use `ref.watch`.
- ❌ Calling notifiers from widget constructors. Use `ref.listen` or button handlers.
- ❌ Stream subscriptions inside widgets — Riverpod owns the lifecycle.
