# Gmail sender conventions — Flutter app

All Gmail API calls go through `lib/core/gmail/gmail_client.dart`.

```dart
abstract class GmailClient {
  Future<SendResult> sendApplicationEmail({
    required String to,
    required String subject,
    required String bodyText,
    String? bodyHtml,
    required List<EmailAttachment> attachments,
    required String profileName,
    required String categoryName,
  });
}
```

## Scope
`gmail.send` only. Same as extension.

## MIME construction
- Use the `enough_mail` package's MIME builder for correctness with attachments. Do not concatenate strings.
- `multipart/mixed` containing a `multipart/alternative` (text + optional html) and one part per attachment.
- Encode the assembled MIME with base64url before posting to `users.messages.send`.

## Send queue
- A single `SendQueueNotifier` (Riverpod `AsyncNotifier`) manages an ordered queue.
- Internally uses an `rxdart` `BehaviorSubject<List<SendJob>>`; processor uses `concatMap` to enforce serial execution + 600ms throttle between sends.
- Queue is persisted to `flutter_secure_storage` so kills/restarts resume.
- Background sends on Android via WorkManager (`workmanager` package) with constraints: `NetworkType.connected`, `requiresBatteryNotLow=true`. iOS uses BGProcessingTask.

## Quota handling
Same as extension: 250 quota units/sec; `messages.send` = 100 units. ~2 sends/sec sustained. Daily caps surfaced in dashboard with 80% warning.

On 429 / `rateLimitExceeded` → exponential backoff (1s, 2s, 4s, 8s, 16s, max 5 retries) → if still failing, mark job `failed`.

## After success
1. Append entry to `sent_emails.json` via `DriveClient.writeJson` with ETag merge.
2. Update `stats.json` counters.
3. Emit `EmailSent` event on a Riverpod `StreamProvider` so dashboard updates without refetch.

## After failure
- Increment retry, persist job, surface toast on terminal failure.
- Failed jobs NOT written to `sent_emails.json`.

## Templates
- `email_template.md` parsed via `front_matter` package.
- Body + subject pass through `lib/core/template/interpolate.dart` (whitelist of keys: `recipientName`, `role`, `company`, `myName`, `myLink`).
- Unknown placeholders left visible (not stripped) so user sees what's missing.

## Logging
Same redaction rules as extension (recipient as sha256 prefix, never tokens or bodies).
