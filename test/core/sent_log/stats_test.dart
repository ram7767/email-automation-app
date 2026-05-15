import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/stats.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../_helpers/sent_factories.dart';

void main() {
  group('totalSent', () {
    test('returns 0 for empty', () {
      expect(totalSent(const []), 0);
    });
    test('counts all entries', () {
      expect(totalSent([sentEntry(), sentEntry(id: 'b'), sentEntry(id: 'c')]), 3);
    });
  });

  group('sentToday', () {
    final now = DateTime.utc(2026, 5, 16, 14, 30);

    test('returns 0 for empty list', () {
      expect(sentToday(const [], now: now), 0);
    });

    test('includes UTC start-of-day boundary', () {
      final entries = [
        sentEntry(sentAt: '2026-05-16T00:00:00.000Z'),
        sentEntry(id: 'b', sentAt: '2026-05-16T23:59:59.999Z'),
      ];
      expect(sentToday(entries, now: now), 2);
    });

    test('excludes the previous and next day', () {
      final entries = [
        sentEntry(sentAt: '2026-05-15T23:59:59.999Z'),
        sentEntry(id: 'b', sentAt: '2026-05-17T00:00:00.000Z'),
      ];
      expect(sentToday(entries, now: now), 0);
    });
  });

  group('sentLast7Days', () {
    final now = DateTime.utc(2026, 5, 16, 12);

    test('returns 0 on empty', () {
      expect(sentLast7Days(const [], now: now), 0);
    });

    test('includes entries within 7d window to the second', () {
      final entries = [
        // 7d - 1 sec ago — included
        sentEntry(sentAt: now.subtract(const Duration(days: 7) - const Duration(seconds: 1)).toIso8601String()),
        // exactly now
        sentEntry(id: 'b', sentAt: now.toIso8601String()),
        // 7d + 1 sec ago — excluded
        sentEntry(id: 'c', sentAt: now.subtract(const Duration(days: 7, seconds: 1)).toIso8601String()),
      ];
      expect(sentLast7Days(entries, now: now), 2);
    });
  });

  group('byProfile / byCategory', () {
    final entries = [
      sentEntry(profileName: 'Flutter', categoryName: 'Senior'),
      sentEntry(id: 'b', profileName: 'Flutter', categoryName: 'Senior'),
      sentEntry(id: 'c', profileName: 'Flutter', categoryName: 'Lead'),
      sentEntry(id: 'd', profileName: 'Backend', categoryName: 'Senior'),
    ];

    test('byProfile sorted descending by count', () {
      final out = byProfile(entries);
      expect(out.keys.toList(), ['Flutter', 'Backend']);
      expect(out['Flutter'], 3);
      expect(out['Backend'], 1);
    });

    test('byCategory sorted descending by count', () {
      final out = byCategory(entries);
      expect(out.keys.toList(), ['Senior', 'Lead']);
      expect(out['Senior'], 3);
      expect(out['Lead'], 1);
    });

    test('byCategory respects profileFilter', () {
      final out = byCategory(entries, profileFilter: 'Flutter');
      expect(out['Senior'], 2);
      expect(out['Lead'], 1);
      expect(out.containsKey('Backend'), isFalse);
    });

    test('returns empty map on empty input', () {
      expect(byProfile(const []), isEmpty);
      expect(byCategory(const []), isEmpty);
    });
  });

  group('byClient', () {
    test('returns 0 counts for both clients on empty', () {
      final out = byClient(const []);
      expect(out['extension'], 0);
      expect(out['flutter-app'], 0);
    });

    test('counts split between extension and flutter-app', () {
      final entries = [
        sentEntry(),
        sentEntry(id: 'b', client: SentClient.extension),
        sentEntry(id: 'c', client: SentClient.extension),
      ];
      final out = byClient(entries);
      expect(out['flutter-app'], 1);
      expect(out['extension'], 2);
    });
  });

  group('topRecipients', () {
    test('empty list returns empty', () {
      expect(topRecipients(const []), isEmpty);
    });

    test('limit <= 0 returns empty', () {
      expect(topRecipients([sentEntry()], limit: 0), isEmpty);
    });

    test('counts and orders descending then alphabetic', () {
      final entries = [
        sentEntry(recipientHash: 'aaaaaaaa'),
        sentEntry(id: '2', recipientHash: 'aaaaaaaa'),
        sentEntry(id: '3', recipientHash: 'bbbbbbbb'),
        sentEntry(id: '4', recipientHash: 'cccccccc'),
        sentEntry(id: '5', recipientHash: 'cccccccc'),
      ];
      final top = topRecipients(entries);
      expect(top.length, 3);
      expect(top[0].hash, 'aaaaaaaa');
      expect(top[0].count, 2);
      expect(top[1].hash, 'cccccccc');
      expect(top[1].count, 2);
      expect(top[2].hash, 'bbbbbbbb');
      expect(top[2].count, 1);
    });

    test('respects limit', () {
      final entries = [
        for (var i = 0; i < 5; i++)
          sentEntry(id: '$i', recipientHash: 'aaaaaaa$i'),
      ];
      expect(topRecipients(entries, limit: 2).length, 2);
    });
  });
}
