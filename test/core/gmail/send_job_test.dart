import 'package:email_automation/core/gmail/send_job.dart';
import 'package:flutter_test/flutter_test.dart';

SendJob _job({
  String id = 'job1',
  SendJobStatus status = SendJobStatus.queued,
  int attempts = 0,
  String? lastError,
  String? sentAt,
  String? gmailMessageId,
}) =>
    SendJob(
      id: id,
      to: 'r@example.com',
      subject: 'Sub',
      bodyText: 'body',
      attachments: const [
        SendJobAttachmentRef(
          resumeId: 'r1',
          fileId: 'f1',
          filename: 'r.pdf',
          mimeType: 'application/pdf',
        ),
      ],
      profileId: 'p1',
      profileName: 'Flutter',
      categoryId: 'c1',
      categoryName: 'Senior',
      sourceUrl: 'https://example.com',
      status: status,
      attempts: attempts,
      lastError: lastError,
      createdAt: '2026-05-15T12:00:00.000Z',
      sentAt: sentAt,
      gmailMessageId: gmailMessageId,
    );

void main() {
  group('SendJob JSON round-trip', () {
    test('preserves all fields through toJson/fromJson', () {
      final original = _job(
        status: SendJobStatus.sending,
        attempts: 2,
        lastError: 'previous failure',
        sentAt: '2026-05-15T13:00:00.000Z',
        gmailMessageId: 'gm-1',
      );
      final j = original.toJson();
      final round = SendJob.fromJson(j);
      expect(round.id, original.id);
      expect(round.to, original.to);
      expect(round.subject, original.subject);
      expect(round.bodyText, original.bodyText);
      expect(round.attachments.length, 1);
      expect(round.attachments.first.resumeId, 'r1');
      expect(round.attachments.first.fileId, 'f1');
      expect(round.attachments.first.filename, 'r.pdf');
      expect(round.attachments.first.mimeType, 'application/pdf');
      expect(round.profileId, original.profileId);
      expect(round.profileName, original.profileName);
      expect(round.categoryId, original.categoryId);
      expect(round.categoryName, original.categoryName);
      expect(round.sourceUrl, original.sourceUrl);
      expect(round.status, SendJobStatus.sending);
      expect(round.attempts, 2);
      expect(round.lastError, 'previous failure');
      expect(round.sentAt, '2026-05-15T13:00:00.000Z');
      expect(round.gmailMessageId, 'gm-1');
      expect(round.createdAt, original.createdAt);
    });

    test('omits optional fields when null', () {
      final j = _job().toJson();
      expect(j.containsKey('lastError'), isFalse);
      expect(j.containsKey('sentAt'), isFalse);
      expect(j.containsKey('gmailMessageId'), isFalse);
    });
  });

  group('SendJobStatus.fromWire', () {
    test('parses each known wire value', () {
      expect(SendJobStatus.fromWire('queued'), SendJobStatus.queued);
      expect(SendJobStatus.fromWire('sending'), SendJobStatus.sending);
      expect(SendJobStatus.fromWire('sent'), SendJobStatus.sent);
      expect(SendJobStatus.fromWire('failed'), SendJobStatus.failed);
    });

    test('throws on unknown wire value', () {
      expect(() => SendJobStatus.fromWire('bogus'), throwsArgumentError);
    });
  });

  group('SendJob status transitions via copyWith', () {
    test('queued -> sending -> sent', () {
      final queued = _job();
      final sending = queued.copyWith(status: SendJobStatus.sending);
      expect(sending.status, SendJobStatus.sending);
      final sent = sending.copyWith(
        status: SendJobStatus.sent,
        sentAt: '2026-05-16T00:00:00.000Z',
        gmailMessageId: 'gm-final',
      );
      expect(sent.status, SendJobStatus.sent);
      expect(sent.sentAt, '2026-05-16T00:00:00.000Z');
      expect(sent.gmailMessageId, 'gm-final');
    });

    test('attempt increment + lastError carries forward', () {
      final j1 = _job(attempts: 1, lastError: 'x');
      final j2 = j1.copyWith(attempts: 2);
      expect(j2.attempts, 2);
      expect(j2.lastError, 'x');
    });

    test('clearLastError wipes lastError', () {
      final j1 = _job(lastError: 'oops');
      final j2 = j1.copyWith(clearLastError: true);
      expect(j2.lastError, isNull);
    });
  });
}
