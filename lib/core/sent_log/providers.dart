import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:email_automation/core/sent_log/stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final sentLogRepositoryProvider = Provider<SentLogRepository>((ref) {
  final client = ref.watch(driveClientProvider);
  return SentLogRepository(client);
});

final sentLogStreamProvider = StreamProvider<SentEmailsLog>((ref) async* {
  await ref.watch(driveBootstrapProvider.future);
  final repo = ref.watch(sentLogRepositoryProvider);
  yield* repo.watch();
});

final sentLogAllShardsProvider =
    FutureProvider.family<List<SentEntry>, int?>((ref, maxShards) async {
  await ref.watch(driveBootstrapProvider.future);
  final repo = ref.watch(sentLogRepositoryProvider);
  return repo.readAllShards(maxShards: maxShards);
});

class DashboardStats {
  const DashboardStats({
    required this.total,
    required this.today,
    required this.last7Days,
    required this.byProfile,
    required this.byCategory,
    required this.byClient,
    required this.recent,
  });

  final int total;
  final int today;
  final int last7Days;
  final Map<String, int> byProfile;
  final Map<String, int> byCategory;
  final Map<String, int> byClient;
  final List<SentEntry> recent;
}

DashboardStats computeDashboardStats(SentEmailsLog log, {DateTime? now}) {
  final entries = log.entries;
  final sorted = [...entries]..sort((a, b) => b.sentAt.compareTo(a.sentAt));
  return DashboardStats(
    total: totalSent(entries),
    today: sentToday(entries, now: now),
    last7Days: sentLast7Days(entries, now: now),
    byProfile: byProfile(entries),
    byCategory: byCategory(entries),
    byClient: byClient(entries),
    recent: sorted.take(10).toList(),
  );
}

final dashboardStatsProvider = Provider<AsyncValue<DashboardStats>>((ref) {
  final logAsync = ref.watch(sentLogStreamProvider);
  return logAsync.whenData(computeDashboardStats);
});
