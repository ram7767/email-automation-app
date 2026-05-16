import 'dart:typed_data';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/send_job.dart';
import 'package:email_automation/core/gmail/send_queue.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDrive extends Mock implements DriveClient {}

class _MockSentLog extends Mock implements SentLogRepository {}

class _StubGmail implements GmailClient {
  _StubGmail();

  final List<List<dynamic>> calls = [];
  Future<SendResult> Function(int call)? scriptedResponse;

  @override
  Future<SendResult> sendApplicationEmail({
    required String to,
    required String subject,
    required String bodyText,
    required List<EmailAttachment> attachments,
    required String profileName,
    required String categoryName,
    String? bodyHtml,
    String? sourceUrl,
  }) async {
    calls.add([to, subject, bodyText, attachments.length, profileName]);
    if (scriptedResponse == null) {
      return SendResult(
        gmailMessageId: 'gm-${calls.length}',
        gmailThreadId: 'th-${calls.length}',
        recipientHash: HttpGmailClient.hashRecipient(to),
      );
    }
    return scriptedResponse!(calls.length);
  }
}


void _registerFallbacks() {
  registerFallbackValue(SentEntry(
    id: '00000000-0000-0000-0000-000000000000',
    sentAt: '2026-05-15T00:00:00.000Z',
    profileName: 'p',
    categoryName: 'c',
    recipientHash: '00000000',
    gmailMessageId: 'g',
    client: SentClient.flutterApp,
  ));
}

Future<void> _settle({int times = 30}) async {
  for (var i = 0; i < times; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(_registerFallbacks);

  late _MockDrive drive;
  late _MockSentLog sentLog;
  late _StubGmail gmail;
  late InMemorySendQueueStorage storage;
  late List<Duration> throttles;
  late int clockTickMs;

  setUp(() {
    drive = _MockDrive();
    sentLog = _MockSentLog();
    gmail = _StubGmail();
    storage = InMemorySendQueueStorage();
    throttles = [];
    clockTickMs = 0;

    when(() => drive.downloadFileBytes(any())).thenAnswer(
      (_) async => Uint8List.fromList([1, 2, 3]),
    );
    when(() => sentLog.append(any())).thenAnswer((_) async {});
  });

  SendQueue makeQueue() {
    return SendQueue(
      storage: storage,
      gmail: gmail,
      drive: drive,
      sentLog: sentLog,
      clock: () =>
          DateTime.utc(2026, 5, 15).add(Duration(milliseconds: clockTickMs++)),
      throttle: (d) async => throttles.add(d),
    );
  }

  Future<void> enqueueDefault(SendQueue q, {String to = 'r@example.com'}) =>
      q.enqueue(
        to: to,
        subject: 'Subject',
        bodyText: 'Body',
        profileId: 'p1',
        profileName: 'Flutter',
        categoryId: 'c1',
        categoryName: 'Senior',
        attachments: const [
          SendJobAttachmentRef(
            resumeId: 'res1',
            fileId: 'file-1',
            filename: 'r.pdf',
            mimeType: 'application/pdf',
          ),
        ],
      );

  group('enqueue + processing', () {
    test('processes a single job, calls Gmail, appends SentEntry', () async {
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue);
      await _settle();

      expect(gmail.calls.length, 1);
      verify(() => sentLog.append(any())).called(1);
      verify(() => drive.downloadFileBytes('file-1')).called(1);

      final job = queue.current.single;
      expect(job.status, SendJobStatus.sent);
      expect(job.gmailMessageId, isNotNull);
      expect(job.sentAt, isNotNull);
      await queue.dispose();
    });

    test('processes multiple jobs in createdAt order, serially', () async {
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue, to: 'a@example.com');
      await enqueueDefault(queue, to: 'b@example.com');
      await enqueueDefault(queue, to: 'c@example.com');
      await _settle(times: 60);

      expect(gmail.calls.map((c) => c.first).toList(),
          ['a@example.com', 'b@example.com', 'c@example.com']);
      expect(queue.current.every((j) => j.status == SendJobStatus.sent), isTrue);
      // Throttle delay should have been invoked between jobs.
      expect(throttles.length, greaterThanOrEqualTo(3));
      expect(throttles.first, const Duration(milliseconds: 600));
      await queue.dispose();
    });
  });

  group('persistence', () {
    test('jobs survive a simulated restart (stored to storage)', () async {
      final q1 = makeQueue();
      await q1.hydrate();
      // Enqueue but do NOT let it be processed: stub gmail to throw forever.
      gmail.scriptedResponse = (_) async => throw GmailException('boom');
      await enqueueDefault(q1);
      await _settle(times: 80);
      // After 5 attempts, it should be failed.
      final failedJob = q1.current.single;
      expect(failedJob.status, SendJobStatus.failed);
      await q1.dispose();

      // Storage should have it.
      final raw = await storage.read();
      expect(raw, isNotNull);
      expect(raw, contains('"status":"failed"'));

      // Restart: a new queue picks the job up from storage.
      gmail = _StubGmail(); // success path
      throttles = [];
      clockTickMs = 100;
      final q2 = makeQueue();
      await q2.hydrate();
      expect(q2.current.length, 1);
      expect(q2.current.first.id, failedJob.id);
      expect(q2.current.first.status, SendJobStatus.failed);
      await q2.dispose();
    });
  });

  group('retry + max attempts', () {
    test('failed sends are re-queued until 5 attempts then marked failed',
        () async {
      gmail.scriptedResponse = (_) async => throw GmailException('boom');
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue);
      await _settle(times: 200);

      expect(gmail.calls.length, 5);
      final job = queue.current.single;
      expect(job.status, SendJobStatus.failed);
      expect(job.attempts, 5);
      expect(job.lastError, contains('boom'));
      await queue.dispose();
    });

    test('retry() resets a failed job and re-attempts it', () async {
      var fail = true;
      gmail.scriptedResponse = (call) async {
        if (fail) {
          throw GmailException('boom');
        }
        return SendResult(
          gmailMessageId: 'gm-$call',
          gmailThreadId: 'th-$call',
          recipientHash: '00000000',
        );
      };
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue);
      await _settle(times: 200);
      final failedId = queue.current.single.id;
      expect(queue.current.single.status, SendJobStatus.failed);

      fail = false;
      await queue.retry(failedId);
      await _settle(times: 60);

      final job = queue.current.single;
      expect(job.status, SendJobStatus.sent);
      expect(job.attempts, 0);
      expect(job.lastError, isNull);
      await queue.dispose();
    });
  });

  group('cancel', () {
    test('removes a queued job', () async {
      final queue = makeQueue();
      // Block sends so the first job stays queued.
      gmail.scriptedResponse = (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return const SendResult(
          gmailMessageId: 'gm-x',
          gmailThreadId: 'th-x',
          recipientHash: '00000000',
        );
      };
      await queue.hydrate();
      await enqueueDefault(queue, to: 'a@example.com');
      await enqueueDefault(queue, to: 'b@example.com');
      final secondId = queue.current.last.id;
      await queue.cancel(secondId);

      expect(queue.current.any((j) => j.id == secondId), isFalse);
      await queue.dispose();
    });
  });

  group('SentLog integration', () {
    test('appends with correct profileName, categoryName, subject, hash',
        () async {
      SentEntry? captured;
      when(() => sentLog.append(any())).thenAnswer((inv) async {
        captured = inv.positionalArguments.first as SentEntry;
      });
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue, to: 'Hello@Example.com');
      await _settle(times: 30);

      expect(captured, isNotNull);
      expect(captured!.profileName, 'Flutter');
      expect(captured!.categoryName, 'Senior');
      expect(captured!.subject, 'Subject');
      expect(captured!.client, SentClient.flutterApp);
      expect(captured!.recipientHash,
          HttpGmailClient.hashRecipient('Hello@Example.com'));
      expect(captured!.resumeName, 'r.pdf');
      await queue.dispose();
    });

    test('failed sends do NOT append to sent log', () async {
      gmail.scriptedResponse = (_) async => throw GmailException('boom');
      final queue = makeQueue();
      await queue.hydrate();
      await enqueueDefault(queue);
      await _settle(times: 200);
      verifyNever(() => sentLog.append(any()));
      await queue.dispose();
    });
  });
}
