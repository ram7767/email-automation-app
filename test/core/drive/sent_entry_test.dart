import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../_helpers/sent_factories.dart';

void main() {
  group('SentEntry.fromJson / toJson', () {
    test('round-trips with all required fields', () {
      final entry = sentEntry();
      final round = SentEntry.fromJson(entry.toJson());
      expect(round.id, entry.id);
      expect(round.sentAt, entry.sentAt);
      expect(round.profileName, entry.profileName);
      expect(round.categoryName, entry.categoryName);
      expect(round.recipientHash, entry.recipientHash);
      expect(round.subject, entry.subject);
      expect(round.gmailMessageId, entry.gmailMessageId);
      expect(round.client, SentClient.flutterApp);
    });

    test('round-trips with all optional fields populated', () {
      final entry = sentEntry(
        gmailThreadId: 'thr_1',
        resumeName: 'resume.pdf',
        sourceUrl: 'https://linkedin.com/jobs/123',
        client: SentClient.extension,
      );
      final round = SentEntry.fromJson(entry.toJson());
      expect(round.gmailThreadId, 'thr_1');
      expect(round.resumeName, 'resume.pdf');
      expect(round.sourceUrl, 'https://linkedin.com/jobs/123');
      expect(round.client, SentClient.extension);
    });

    test('omits null optional fields from toJson', () {
      final entry = sentEntry();
      final json = entry.toJson();
      expect(json.containsKey('resumeName'), isFalse);
      expect(json.containsKey('gmailThreadId'), isFalse);
      expect(json.containsKey('sourceUrl'), isFalse);
    });

    test('throws SchemaException on missing required field', () {
      final j = sentEntry().toJson()..remove('recipientHash');
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('throws SchemaException on extra unknown property', () {
      final j = sentEntry().toJson()..['unexpectedField'] = 'x';
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('rejects bad recipientHash (uppercase)', () {
      final j = sentEntry().toJson()..['recipientHash'] = 'ABCD1234';
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('rejects bad recipientHash (wrong length)', () {
      final j = sentEntry().toJson()..['recipientHash'] = 'abcd123';
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('rejects subject longer than 200 chars', () {
      final j = sentEntry().toJson()..['subject'] = 'x' * 201;
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('rejects unknown client value', () {
      final j = sentEntry().toJson()..['client'] = 'mobile-app';
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('rejects non-string required field', () {
      final j = sentEntry().toJson()..['profileName'] = 42;
      expect(() => SentEntry.fromJson(j), throwsA(isA<SchemaException>()));
    });

    test('sentAtUtc parses ISO timestamp', () {
      final e = sentEntry(sentAt: '2026-05-10T08:30:00Z');
      expect(e.sentAtUtc.year, 2026);
      expect(e.sentAtUtc.month, 5);
      expect(e.sentAtUtc.day, 10);
    });
  });

  group('SentEmailsLog.validate', () {
    test('parses valid log', () {
      final log = SentEmailsLog.validate(sentLogJson(entries: [sentEntry()]));
      expect(log.schemaVersion, 1);
      expect(log.currentShard, 'sent_emails_2026-05.json');
      expect(log.entries.length, 1);
    });

    test('rejects schemaVersion != 1', () {
      final j = sentLogJson()..['schemaVersion'] = 2;
      expect(() => SentEmailsLog.validate(j), throwsA(isA<SchemaException>()));
    });

    test('rejects missing currentShard', () {
      final j = sentLogJson()..remove('currentShard');
      expect(() => SentEmailsLog.validate(j), throwsA(isA<SchemaException>()));
    });

    test('rejects empty currentShard', () {
      final j = sentLogJson()..['currentShard'] = '';
      expect(() => SentEmailsLog.validate(j), throwsA(isA<SchemaException>()));
    });

    test('rejects unknown property at root', () {
      final j = sentLogJson()..['extra'] = 1;
      expect(() => SentEmailsLog.validate(j), throwsA(isA<SchemaException>()));
    });

    test('rejects non-array entries', () {
      final j = sentLogJson()..['entries'] = 'oops';
      expect(() => SentEmailsLog.validate(j), throwsA(isA<SchemaException>()));
    });

    test('fromJson is alias for validate', () {
      final log = SentEmailsLog.fromJson(sentLogJson());
      expect(log.entries, isEmpty);
    });
  });

  group('SentEmailsLog.empty + shardNameFor', () {
    test('shardNameFor formats as YYYY-MM in UTC', () {
      expect(
        SentEmailsLog.shardNameFor(DateTime.utc(2026, 5, 16)),
        'sent_emails_2026-05.json',
      );
      expect(
        SentEmailsLog.shardNameFor(DateTime.utc(2026, 1, 1)),
        'sent_emails_2026-01.json',
      );
    });

    test('empty has correct currentShard for given moment', () {
      final empty = SentEmailsLog.empty(now: DateTime.utc(2026, 7, 4));
      expect(empty.entries, isEmpty);
      expect(empty.currentShard, 'sent_emails_2026-07.json');
      expect(empty.schemaVersion, 1);
    });
  });

  group('SentClient.fromWire', () {
    test('parses extension and flutter-app', () {
      expect(SentClient.fromWire('extension'), SentClient.extension);
      expect(SentClient.fromWire('flutter-app'), SentClient.flutterApp);
    });

    test('throws on unknown client', () {
      expect(() => SentClient.fromWire('cli'), throwsA(isA<SchemaException>()));
    });
  });

  group('SentEmailsLog.copyWith', () {
    test('replaces only specified fields', () {
      final log = SentEmailsLog(
        schemaVersion: 1,
        currentShard: 'sent_emails_2026-05.json',
        entries: [sentEntry()],
      );
      final c = log.copyWith(currentShard: 'sent_emails_2026-06.json');
      expect(c.currentShard, 'sent_emails_2026-06.json');
      expect(c.entries.length, 1);
    });
  });
}
