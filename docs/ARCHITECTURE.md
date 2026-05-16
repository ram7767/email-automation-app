# EmailAutomation — Architecture

> NOTE: If a referenced file path no longer exists, refresh this doc.

## Two-app, no-server design

```
+------------------+        +-------------------+
|  Flutter app     |        | Chrome extension  |
|  (read + write)  |        | (write only)      |
+--------+---------+        +---------+---------+
         |                            |
         |  Drive REST + Gmail REST   |
         v                            v
   +-----+-------+              +-----+----+
   | Google Drive|              |  Gmail   |
   | (backend)   |              |   API    |
   +-------------+              +----------+
```

There is no server. Google Drive is the database. Both apps are clients; they cooperate by writing byte-compatible JSON files.

## Drive folder layout

Per `schemas/profiles_index.schema.json`:

```
EmailAutomation/                     <- root folder, fileId = rootFolderId
  metadata/
    profiles_index.json              <- single source of truth (manifest)
    sent_emails.json                 <- append-only send log (current month)
    sent_emails_YYYY-MM.json         <- prior-month shards
  profiles/
    <profile-uuid>/
      <category-uuid>/
        description.md
        email_template.md
        resumes/
          <resume-uuid>.pdf
```

`profiles_index.json` carries `schemaVersion`, `rootFolderId`, `updatedAt`, `updatedBy`, `profiles[]` (each with `categories[]` → `resumes[]`). All cross-references use Drive `fileId`s + UUIDs.

## Schema versioning + migration
- `schemaVersion: 1` today. Bumped only for non-backward-compatible changes.
- Bumping requires a migrator in **both** apps shipped before users see the new version. Old clients refuse to write `> known` versions and surface "Update required".
- See `.claude/skills/drive-client.md` for the read-modify-write + ETag-merge protocol.

## Why dashboard + history live in the app only
- **Mobile is always-on, desktop browser isn't.** History needs longitudinal data; the extension only sees one tab.
- **Aggregation uses native list/scroll perf.** Flutter's `ListView.builder` + Riverpod streams beat MV3 popups (which die when closed).
- **Single review surface = one place to fix bugs.**

The extension still WRITES `sent_emails.json` — that's the contract.

## Riverpod taxonomy
| Layer | Example | Purpose |
|---|---|---|
| **Service** | `DriveClient`, `GmailClient` | Stateless, talks to APIs |
| **Repository** | `ProfilesRepository`, `SentLogRepository` | Caches + reconciles + ETag merges |
| **Notifier** | `ProfilesNotifier`, `SendQueueNotifier` | Owns mutable UI state |
| **UI provider** | `dashboardStatsProvider` | Derived/selectable; widgets watch these |

Conventions in `.claude/skills/riverpod-patterns.md`. Widgets only `ref.watch` UI providers — never services.

## Test architecture
- **Unit:** `mocktail` for repos/notifiers, pure functions for stats/MIME/interpolation
- **Widget:** narrowly scoped — one per screen for routing/empty/error states
- **Integration:** `integration_test/` — sign-in flow, profile create flow (against a fake Drive)
- **Coverage gate:** `≥85%` on `lib/core/**`
- See `.claude/skills/testing.md`

## Release pipeline

```
develop branch ----push----> CI: analyze + test --> debug APK --> rolling prerelease
                                                              \
   tag v1.2.3 ----push----> CI: analyze + test ---> signed split-ABI APKs + AAB
                                                          |
                                              +-----------+-----------+
                                              v                       v
                                       GitHub Release        Play Store internal track
```

Same pattern for the extension repo, ending at the Chrome Web Store (manual review).

## Security boundary

```
+-----------------------------+
|  Device                     |
|  +-----------------------+  |
|  |  flutter_secure_storage|  |  <- access + refresh tokens
|  |  (Keychain / EncSP)    |  |
|  +----------+-------------+  |
|             |                |
|  +----------v-------------+  |
|  |  App process           |  |
|  |  - googleapis client   |  |
|  |  - dio (raw uploads)   |  |
|  +----------+-------------+  |
+-------------|----------------+
              | TLS
              v
       +------+------+
       | Google APIs |
       +-------------+
```

Boundary rules:
- **Token storage:** never in `SharedPreferences`, never in logs. Always `flutter_secure_storage`.
- **Scope minimization:** `drive.file` (not full Drive), `gmail.send` (not read).
- **ETag conflicts:** every write to `profiles_index.json` and `sent_emails.json` carries `If-Match`. On 412, repo refetches, replays mutation, retries once. After that, surface a merge UI.
- **Network security config:** TLS only; cleartext disabled in `android/app/src/main/res/xml/network_security_config.xml`.
- **Obfuscation + ProGuard/R8** in release. Symbols archived per release.
- See `.claude/skills/security.md`.

---
_Last reviewed: 2026-05-16_
