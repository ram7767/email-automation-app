import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../_helpers/sent_factories.dart';

void main() {
  group('computeDashboardStats', () {
    test('produces deterministic stats from log entries', () {
      final now = DateTime.utc(2026, 5, 16, 12);
      final log = SentEmailsLog(
        schemaVersion: 1,
        currentShard: 'sent_emails_2026-05.json',
        entries: [
          sentEntry(id: '1', sentAt: '2026-05-16T10:00:00Z', profileName: 'Flutter'),
          sentEntry(id: '2', sentAt: '2026-05-15T10:00:00Z', profileName: 'Flutter'),
          sentEntry(id: '3', sentAt: '2026-05-10T10:00:00Z', profileName: 'Backend',
              client: SentClient.extension),
        ],
      );
      final stats = computeDashboardStats(log, now: now);
      expect(stats.total, 3);
      expect(stats.today, 1);
      expect(stats.last7Days, 3);
      expect(stats.byProfile['Flutter'], 2);
      expect(stats.byProfile['Backend'], 1);
      expect(stats.byClient['flutter-app'], 2);
      expect(stats.byClient['extension'], 1);
      expect(stats.recent.first.id, '1');
    });

    test('returns zeroed stats for empty log', () {
      final empty = SentEmailsLog.empty(now: DateTime.utc(2026, 5, 16));
      final stats = computeDashboardStats(empty, now: DateTime.utc(2026, 5, 16));
      expect(stats.total, 0);
      expect(stats.today, 0);
      expect(stats.last7Days, 0);
      expect(stats.recent, isEmpty);
    });

    test('caps recent at 10 entries', () {
      final entries = [
        for (var i = 0; i < 25; i++)
          sentEntry(id: '$i', sentAt: '2026-05-16T${i.toString().padLeft(2, '0')}:00:00Z'),
      ];
      final log = SentEmailsLog(
        schemaVersion: 1,
        currentShard: 'sent_emails_2026-05.json',
        entries: entries,
      );
      final stats = computeDashboardStats(log, now: DateTime.utc(2026, 5, 16, 23));
      expect(stats.recent.length, 10);
    });
  });

  group('DashboardStats record', () {
    test('exposes all expected fields', () {
      final s = const DashboardStats(
        total: 1,
        today: 1,
        last7Days: 1,
        byProfile: {},
        byCategory: {},
        byClient: {},
        recent: [],
      );
      expect(s.total, 1);
      expect(s.byProfile, isEmpty);
    });
  });
}
