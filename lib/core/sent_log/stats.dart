import 'package:email_automation/core/drive/sent_entry.dart';

class RecipientCount {
  const RecipientCount({required this.hash, required this.count});
  final String hash;
  final int count;
}

int totalSent(List<SentEntry> entries) => entries.length;

int sentToday(List<SentEntry> entries, {DateTime? now}) {
  final ref = (now ?? DateTime.now()).toUtc();
  final start = DateTime.utc(ref.year, ref.month, ref.day);
  final end = start.add(const Duration(days: 1));
  return _countInRange(entries, start, end);
}

int sentLast7Days(List<SentEntry> entries, {DateTime? now}) {
  final ref = (now ?? DateTime.now()).toUtc();
  final start = ref.subtract(const Duration(days: 7));
  return _countInRange(entries, start, ref.add(const Duration(microseconds: 1)));
}

Map<String, int> byProfile(List<SentEntry> entries) {
  final counts = <String, int>{};
  for (final e in entries) {
    counts.update(e.profileName, (v) => v + 1, ifAbsent: () => 1);
  }
  return _sortedDescending(counts);
}

Map<String, int> byCategory(
  List<SentEntry> entries, {
  String? profileFilter,
}) {
  final counts = <String, int>{};
  for (final e in entries) {
    if (profileFilter != null && e.profileName != profileFilter) continue;
    counts.update(e.categoryName, (v) => v + 1, ifAbsent: () => 1);
  }
  return _sortedDescending(counts);
}

Map<String, int> byClient(List<SentEntry> entries) {
  final counts = <String, int>{
    SentClient.extension.wire: 0,
    SentClient.flutterApp.wire: 0,
  };
  for (final e in entries) {
    counts.update(e.client.wire, (v) => v + 1, ifAbsent: () => 1);
  }
  return counts;
}

List<RecipientCount> topRecipients(
  List<SentEntry> entries, {
  int limit = 10,
}) {
  if (limit <= 0) return const [];
  final counts = <String, int>{};
  for (final e in entries) {
    counts.update(e.recipientHash, (v) => v + 1, ifAbsent: () => 1);
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
  final top = sorted.take(limit).toList();
  return [for (final e in top) RecipientCount(hash: e.key, count: e.value)];
}

int _countInRange(List<SentEntry> entries, DateTime start, DateTime end) {
  var n = 0;
  for (final e in entries) {
    final t = e.sentAtUtc;
    if (!t.isBefore(start) && t.isBefore(end)) n++;
  }
  return n;
}

Map<String, int> _sortedDescending(Map<String, int> counts) {
  final list = counts.entries.toList()
    ..sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
  return <String, int>{for (final e in list) e.key: e.value};
}
