import 'dart:async';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../_helpers/sent_factories.dart';

class _MockClient extends Mock implements DriveClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  late _MockClient client;

  setUp(() {
    client = _MockClient();
  });

  SentLogRepository makeRepo({DateTime? now}) => SentLogRepository(
        client,
        clock: now == null ? null : () => now.toUtc(),
      );

  void stubFind(String name, String? id) {
    when(() => client.findMetadataFile(name)).thenAnswer((_) async => id);
  }

  void stubRead(String fileId, Map<String, dynamic> body, {String? etag}) {
    when(() => client.readMetadataJson(fileId)).thenAnswer(
      (_) async =>
          JsonWithEtag(value: body, etag: etag, fileId: fileId),
    );
  }

  group('read', () {
    test('returns parsed log when file exists', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead('log_id', sentLogJson(entries: [sentEntry()]), etag: 'W/"1"');

      final repo = makeRepo();
      final log = await repo.read();
      expect(log.entries.length, 1);
      expect(log.currentShard, 'sent_emails_2026-05.json');
      expect(repo.cached, isNotNull);
    });

    test('throws SchemaException on malformed JSON (missing required field)', () async {
      stubFind('sent_emails.json', 'log_id');
      final bad = sentLogJson()..remove('entries');
      stubRead('log_id', bad);
      final repo = makeRepo();
      await expectLater(repo.read(), throwsA(isA<SchemaException>()));
    });

    test('throws SchemaException on extra unknown root property', () async {
      stubFind('sent_emails.json', 'log_id');
      final bad = sentLogJson()..['mystery'] = true;
      stubRead('log_id', bad);
      final repo = makeRepo();
      await expectLater(repo.read(), throwsA(isA<SchemaException>()));
    });

    test('throws SchemaException on bad recipientHash inside entry', () async {
      stubFind('sent_emails.json', 'log_id');
      final j = sentEntry().toJson()..['recipientHash'] = 'XYZ';
      final bad = <String, dynamic>{
        'schemaVersion': 1,
        'currentShard': 'sent_emails_2026-05.json',
        'entries': [j],
      };
      stubRead('log_id', bad);
      final repo = makeRepo();
      await expectLater(repo.read(), throwsA(isA<SchemaException>()));
    });

    test('returns in-memory empty log when file is absent', () async {
      stubFind('sent_emails.json', null);
      final repo = makeRepo(now: DateTime.utc(2026, 5, 16));
      final log = await repo.read();
      expect(log.entries, isEmpty);
      expect(log.currentShard, 'sent_emails_2026-05.json');
      verifyNever(() => client.readMetadataJson(any()));
    });
  });

  group('readAllShards', () {
    test('walks back through 3 monthly shards in chronological (newest-first) order', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead(
        'log_id',
        sentLogJson(
          shard: 'sent_emails_2026-05.json',
          entries: [sentEntry(id: 'm5', sentAt: '2026-05-10T00:00:00Z')],
        ),
        etag: 'W/"1"',
      );
      stubFind('sent_emails_2026-04.json', 'apr_id');
      stubRead(
        'apr_id',
        sentLogJson(
          shard: 'sent_emails_2026-04.json',
          entries: [sentEntry(id: 'm4', sentAt: '2026-04-15T00:00:00Z')],
        ),
      );
      stubFind('sent_emails_2026-03.json', 'mar_id');
      stubRead(
        'mar_id',
        sentLogJson(
          shard: 'sent_emails_2026-03.json',
          entries: [sentEntry(id: 'm3', sentAt: '2026-03-20T00:00:00Z')],
        ),
      );
      stubFind('sent_emails_2026-02.json', null);

      final repo = makeRepo();
      final entries = await repo.readAllShards();
      expect(entries.map((e) => e.id).toList(), ['m5', 'm4', 'm3']);
    });

    test('stops at maxShards', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead(
        'log_id',
        sentLogJson(
          shard: 'sent_emails_2026-05.json',
          entries: [sentEntry(id: 'm5', sentAt: '2026-05-10T00:00:00Z')],
        ),
      );
      stubFind('sent_emails_2026-04.json', 'apr_id');
      stubRead(
        'apr_id',
        sentLogJson(
          shard: 'sent_emails_2026-04.json',
          entries: [sentEntry(id: 'm4', sentAt: '2026-04-10T00:00:00Z')],
        ),
      );

      final repo = makeRepo();
      final entries = await repo.readAllShards(maxShards: 2);
      expect(entries.map((e) => e.id).toList(), ['m5', 'm4']);
      verifyNever(() => client.findMetadataFile('sent_emails_2026-03.json'));
    });

    test('returns empty when maxShards is 0', () async {
      final repo = makeRepo();
      expect(await repo.readAllShards(maxShards: 0), isEmpty);
      verifyNever(() => client.findMetadataFile(any()));
    });

    test('rolls year boundary (Jan -> previous Dec)', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead(
        'log_id',
        sentLogJson(
          shard: 'sent_emails_2026-01.json',
          entries: [sentEntry(id: 'jan', sentAt: '2026-01-05T00:00:00Z')],
        ),
      );
      stubFind('sent_emails_2025-12.json', 'dec_id');
      stubRead(
        'dec_id',
        sentLogJson(
          shard: 'sent_emails_2025-12.json',
          entries: [sentEntry(id: 'dec', sentAt: '2025-12-30T00:00:00Z')],
        ),
      );
      stubFind('sent_emails_2025-11.json', null);

      final repo = makeRepo();
      final entries = await repo.readAllShards();
      expect(entries.map((e) => e.id).toList(), ['jan', 'dec']);
    });
  });

  group('append', () {
    test('appends to existing shard with If-Match on first try', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead(
        'log_id',
        sentLogJson(entries: [sentEntry(id: 'old')]),
        etag: 'W/"7"',
      );
      when(() => client.patchMetadataJson(
            any(),
            any(),
            ifMatch: any(named: 'ifMatch'),
          )).thenAnswer((inv) async {
        final value = inv.positionalArguments[1] as Map<String, dynamic>;
        expect(inv.namedArguments[#ifMatch], 'W/"7"');
        expect((value['entries'] as List).length, 2);
        return JsonWithEtag(
          value: value,
          etag: 'W/"8"',
          fileId: inv.positionalArguments[0] as String,
        );
      });

      final repo = makeRepo();
      await repo.append(sentEntry(id: 'new'));
      verify(() => client.patchMetadataJson(
            'log_id',
            any(),
            ifMatch: 'W/"7"',
          )).called(1);
    });

    test('creates the file when it is absent', () async {
      var present = false;
      when(() => client.findMetadataFile('sent_emails.json'))
          .thenAnswer((_) async => present ? 'log_id' : null);
      when(() => client.createMetadataJson('sent_emails.json', any()))
          .thenAnswer((inv) async {
        present = true;
        final body = inv.positionalArguments[1] as Map<String, dynamic>;
        expect((body['entries'] as List).length, 1);
        expect(body['currentShard'], 'sent_emails_2026-05.json');
        return 'log_id';
      });

      final repo = makeRepo(now: DateTime.utc(2026, 5, 16));
      await repo.append(sentEntry(id: 'first'));
      verify(() => client.createMetadataJson('sent_emails.json', any())).called(1);
    });

    test('retries on 412, re-reads, then succeeds within 3 attempts', () async {
      stubFind('sent_emails.json', 'log_id');
      var reads = 0;
      when(() => client.readMetadataJson('log_id')).thenAnswer((_) async {
        reads++;
        return JsonWithEtag(
          value: sentLogJson(entries: [sentEntry(id: 'old$reads')]),
          etag: 'W/"$reads"',
          fileId: 'log_id',
        );
      });

      var calls = 0;
      when(() => client.patchMetadataJson(
            any(),
            any(),
            ifMatch: any(named: 'ifMatch'),
          )).thenAnswer((inv) async {
        calls++;
        if (calls == 1) {
          throw PreconditionFailedException(inv.positionalArguments[0] as String);
        }
        return JsonWithEtag(
          value: inv.positionalArguments[1] as Map<String, dynamic>,
          etag: 'W/"final"',
          fileId: inv.positionalArguments[0] as String,
        );
      });

      final repo = makeRepo();
      await repo.append(sentEntry(id: 'new'));
      expect(calls, 2);
      expect(reads, greaterThanOrEqualTo(2));
    });

    test('throws ConcurrentModificationException after 3 failed retries', () async {
      stubFind('sent_emails.json', 'log_id');
      stubRead(
        'log_id',
        sentLogJson(entries: [sentEntry(id: 'old')]),
        etag: 'W/"1"',
      );
      when(() => client.patchMetadataJson(
            any(),
            any(),
            ifMatch: any(named: 'ifMatch'),
          )).thenAnswer((inv) async {
        throw PreconditionFailedException(inv.positionalArguments[0] as String);
      });

      final repo = makeRepo();
      await expectLater(
        repo.append(sentEntry()),
        throwsA(isA<ConcurrentModificationException>()),
      );
      verify(() => client.patchMetadataJson(any(), any(), ifMatch: any(named: 'ifMatch')))
          .called(3);
    });

    test('rolls into a new shard when current shard reaches 500 entries', () async {
      stubFind('sent_emails.json', 'log_id');
      final fullEntries = [
        for (var i = 0; i < 500; i++)
          sentEntry(id: 'full_$i', sentAt: '2026-05-${(i % 28 + 1).toString().padLeft(2, '0')}T00:00:00Z'),
      ];
      stubRead(
        'log_id',
        sentLogJson(
          shard: 'sent_emails_2026-05.json',
          entries: fullEntries,
        ),
        etag: 'W/"full"',
      );

      String? archiveBodyShard;
      String? rootCurrentShard;
      var rootEntries = -1;

      when(() => client.createMetadataJson(any(), any()))
          .thenAnswer((inv) async {
        final name = inv.positionalArguments[0] as String;
        final body = inv.positionalArguments[1] as Map<String, dynamic>;
        archiveBodyShard = name;
        expect((body['entries'] as List).length, 500);
        return 'archived_id';
      });

      when(() => client.patchMetadataJson(
            any(),
            any(),
            ifMatch: any(named: 'ifMatch'),
          )).thenAnswer((inv) async {
        final body = inv.positionalArguments[1] as Map<String, dynamic>;
        rootCurrentShard = body['currentShard'] as String;
        rootEntries = (body['entries'] as List).length;
        return JsonWithEtag(
          value: body,
          etag: 'W/"new"',
          fileId: inv.positionalArguments[0] as String,
        );
      });

      final repo = makeRepo(now: DateTime.utc(2026, 6, 1));
      await repo.append(sentEntry(id: 'rolled'));

      // Archive shard preserves the prior month's name.
      expect(archiveBodyShard, 'sent_emails_2026-05.json');
      // Root pointer updates to the current month.
      expect(rootCurrentShard, 'sent_emails_2026-06.json');
      // Root only contains the new entry.
      expect(rootEntries, 1);
    });
  });

  group('watch', () {
    test('emits initial cached value, then polls for fresh values', () async {
      stubFind('sent_emails.json', 'log_id');
      var counter = 0;
      when(() => client.readMetadataJson('log_id')).thenAnswer((_) async {
        counter++;
        return JsonWithEtag(
          value: sentLogJson(
            entries: [sentEntry(id: 'tick_$counter')],
          ),
          etag: 'W/"$counter"',
          fileId: 'log_id',
        );
      });

      final repo = makeRepo();
      await repo.read();
      final emissions = <String>[];
      final sub = repo
          .watch(pollInterval: const Duration(milliseconds: 20))
          .listen((log) => emissions.add(log.entries.first.id));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await sub.cancel();
      expect(emissions, isNotEmpty);
    });
  });
}
