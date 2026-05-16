# EmailAutomation — End-to-End Flow

> NOTE: If a referenced file path no longer exists, refresh this doc.

This document explains how the Flutter app and Chrome extension cooperate via Google Drive. No backend server exists.

## Components
- **Flutter app** — auth + profile/template/resume CRUD + dashboard + history (read side)
- **Chrome extension** — page-injected modal + Gmail send (write side)
- **Google Drive** — `EmailAutomation/` folder is the single source of truth
- **Gmail API** — `gmail.send` scope; messages flow user → Google directly

---

## 1. Sign-in flow

1. User opens app, taps **Sign in with Google**
2. `google_sign_in` opens the system account picker
3. User picks account, grants Drive (`drive.file`) + Gmail (`gmail.send`) consent
4. Access token stored in `flutter_secure_storage` (Keychain on iOS, EncryptedSharedPreferences on Android)
5. App calls `DriveClient.ensureRoot()` → creates `EmailAutomation/` folder if missing → seeds `metadata/profiles_index.json`
6. Router redirects to Home / Dashboard

```
User           Flutter App                   Google
 |   tap SignIn   |                            |
 |--------------->|                            |
 |                | google_sign_in.signIn()    |
 |                |--------------------------->|
 |   account picker shown                      |
 |<--------------------------------------------|
 |   pick + consent (Drive, Gmail)             |
 |-------------------------------------------->|
 |                |  access token + idToken    |
 |                |<---------------------------|
 |                | secureStorage.write(token) |
 |                | DriveClient.ensureRoot()   |
 |                |--------------------------->|
 |                |  create folder + seed JSON |
 |                |<---------------------------|
 |   Home screen  |                            |
 |<---------------|                            |
```

---

## 2. Profile management flow

1. **Profiles** tab → tap **+ Profile** → enter name (e.g., "Flutter")
2. App calls `DriveClient.createProfile(name)` → creates folder, updates `profiles_index.json` with ETag merge
3. Tap profile → **+ Category** → enter name (e.g., "Senior Developer")
4. Inside category:
   - Upload resumes via `file_picker` → app reads bytes → `DriveClient.uploadResume()`
   - Edit `description.md` and `email_template.md` inline → saved as Drive text files

ETag conflict handling: if Drive returns 412, repo re-fetches index, replays local mutation, retries once. See `.claude/skills/drive-client.md`.

---

## 3. Send-from-extension flow

1. User browses LinkedIn / Indeed
2. Extension content script injects floating **Send via EmailAutomation** button (Shadow DOM modal — no page CSS leakage)
3. User picks **profile → category → resume** → preview interpolated email → **Send**
4. Extension service worker enqueues `QUEUE_SEND` job
5. SW builds RFC-822 MIME (resume attached), `POST` to `gmail.users.messages.send`
6. SW appends entry to `metadata/sent_emails.json` (read-modify-write with ETag)
7. Mobile app's `StreamProvider` re-fetches on next foreground → dashboard updates

```
User      Extension SW           Gmail              Drive
 |  Send   |                       |                   |
 |-------->|                       |                   |
 |         | build MIME            |                   |
 |         | POST messages.send    |                   |
 |         |---------------------->|                   |
 |         |  202 + messageId      |                   |
 |         |<----------------------|                   |
 |         | append to sent_emails.json                |
 |         |---------------------------------------- ->|
 |         |  new ETag                                 |
 |         |<------------------------------------------|
 |  toast  |                                           |
 |<--------|                                           |
```

---

## 4. Dashboard / history flow (mobile-only)

1. App reads `metadata/sent_emails.json` (and prior month shards if present)
2. Pure stats engine (`lib/core/sent_log/`) derives counts: today, last 7d, by profile, by category
3. **History** screen offers search + filter (recipient, company, date range)
4. The Chrome extension does NOT render history — write-only by design

---

## 5. Sign-out flow

1. User taps **Sign out** (Settings)
2. App `POST`s `https://oauth2.googleapis.com/revoke?token=...`
3. `google_sign_in.disconnect()` then `signOut()`
4. `flutter_secure_storage.deleteAll()`
5. Riverpod `authStateProvider` invalidated → router redirects to login
6. Drive data is preserved; user re-signs-in at any time and resumes where they left off

---

## Cross-repo references
- Extension behaviour: see the companion repo `email-automation-extension` — `docs/FLOW.md`
- Shared Drive layout + JSON contracts: `schemas/profiles_index.schema.json`, `schemas/sent_emails.schema.json`
- Conflict-resolution rules: `.claude/skills/drive-client.md`

---
_Last reviewed: 2026-05-16_
