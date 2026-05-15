# Drive client conventions — Flutter app

All Drive API calls go through `lib/core/drive/drive_client.dart`. No widget or feature module imports `googleapis/drive/v3.dart` directly.

## Scope
`https://www.googleapis.com/auth/drive.file` ONLY. Same as extension. Never request `drive` or `drive.readonly`.

## Folder layout (must match extension byte-for-byte — see `schemas/`)
```
EmailAutomation/                         (root)
  profiles/
    <ProfileName>/
      <CategoryName>/
        resumes/<fileName>.pdf
        description.md
        email_template.md
  metadata/
    profiles_index.json
    sent_emails.json
    stats.json
```

## Bootstrap (first login)
Same as extension. Idempotent — checks before creating. Stores `rootFolderId` in `flutter_secure_storage` (so it's not re-derived every launch).

## API surface
```dart
abstract class DriveClient {
  Future<String> ensureRoot();
  Stream<ProfileIndex> watchProfileIndex();          // see reactive-patterns.md
  Future<Profile> createProfile(String name);
  Future<Category> createCategory(String profileId, String name);
  Future<DriveFile> uploadResume(String categoryId, FileBytes bytes, String name);
  Future<JsonWithEtag<T>> readJson<T>(String fileId, T Function(Map<String,dynamic>) fromJson);
  Future<String> writeJson<T>(String fileId, T value, {String? ifMatch});
  Future<Uint8List> downloadBytes(String fileId);
}
```

## Invariants
- Domain objects (`Profile`, `Category`) carry their `fileId` internally but feature widgets never read the field.
- All writes to `profiles_index.json` and `sent_emails.json` use `If-Match`. On 412 → re-read, merge, retry up to 3 times. Surface a typed `ConcurrentModificationException` if all retries fail.
- All requests through `dio` with the auth interceptor (see `security.md`). Built-in retry on 5xx (exponential 500/1000/2000/4000ms, max 4).
- 401 → token refresh once → retry; on second 401 → emit `AuthExpired` event so UI navigates to login.

## Conflict strategy for sent_emails.json
Same as extension. Sharded by month once a shard exceeds 500 entries. `sent_emails.json` always has `currentShard` field pointing at the active file.

## Caching
- In-memory LRU (size 100) of `fileId → metadata` for the app session, cleared on sign-out.
- Never cache file contents to disk except resumes (stored in app cache dir with TTL 7d, key = fileId + revision).

## Reactive watching
`watchProfileIndex()` implementation:
1. Emit cached value immediately (skeleton-free first paint).
2. Subscribe to Drive `changes.watch` if quota allows; otherwise poll every 60s.
3. On any change touching the metadata folder, re-read `profiles_index.json` and emit.
4. Cancellation: `ref.invalidate` or stream listener removal cancels the poll/watch.

## Errors → UI mapping
| Error | UI behavior |
|---|---|
| `AuthExpired` | navigate to login |
| `QuotaExceededException` | toast + back-off counter |
| `ConcurrentModificationException` | toast "Synced from another device, please retry" |
| Network | offline banner + retry button |
