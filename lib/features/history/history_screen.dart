import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:email_automation/core/widgets/app_empty_state.dart';
import 'package:email_automation/core/widgets/app_error_state.dart';
import 'package:email_automation/features/dashboard/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum HistoryDateRange {
  today('Today'),
  last7('7d'),
  last30('30d'),
  all('All');

  const HistoryDateRange(this.label);
  final String label;
}

class HistoryFilters {
  const HistoryFilters({
    this.search = '',
    this.profile,
    this.category,
    this.client,
    this.range = HistoryDateRange.all,
  });

  final String search;
  final String? profile;
  final String? category;
  final SentClient? client;
  final HistoryDateRange range;

  HistoryFilters copyWith({
    String? search,
    Object? profile = _sentinel,
    Object? category = _sentinel,
    Object? client = _sentinel,
    HistoryDateRange? range,
  }) {
    return HistoryFilters(
      search: search ?? this.search,
      profile: profile == _sentinel ? this.profile : profile as String?,
      category: category == _sentinel ? this.category : category as String?,
      client: client == _sentinel ? this.client : client as SentClient?,
      range: range ?? this.range,
    );
  }

  static const _sentinel = Object();
}

final historyMaxShardsProvider = StateProvider<int>((ref) => 1);
final historyFiltersProvider =
    StateProvider<HistoryFilters>((ref) => const HistoryFilters());

List<SentEntry> applyHistoryFilters(
  List<SentEntry> entries,
  HistoryFilters filters, {
  DateTime? now,
}) {
  final ref = (now ?? DateTime.now()).toUtc();
  final start = switch (filters.range) {
    HistoryDateRange.today => DateTime.utc(ref.year, ref.month, ref.day),
    HistoryDateRange.last7 => ref.subtract(const Duration(days: 7)),
    HistoryDateRange.last30 => ref.subtract(const Duration(days: 30)),
    HistoryDateRange.all => null,
  };
  final searchLower = filters.search.toLowerCase();
  return [
    for (final e in entries)
      if (_matches(e, filters, start, searchLower)) e,
  ];
}

bool _matches(
  SentEntry e,
  HistoryFilters f,
  DateTime? start,
  String searchLower,
) {
  if (f.profile != null && e.profileName != f.profile) return false;
  if (f.category != null && e.categoryName != f.category) return false;
  if (f.client != null && e.client != f.client) return false;
  if (start != null && e.sentAtUtc.isBefore(start)) return false;
  if (searchLower.isNotEmpty) {
    final subj = (e.subject ?? '').toLowerCase();
    final hash = e.recipientHash.toLowerCase();
    if (!subj.contains(searchLower) && !hash.startsWith(searchLower)) {
      return false;
    }
  }
  return true;
}

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maxShards = ref.watch(historyMaxShardsProvider);
    final entriesAsync = ref.watch(sentLogAllShardsProvider(maxShards));
    final filters = ref.watch(historyFiltersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(sentLogAllShardsProvider),
        child: entriesAsync.when(
          loading: () => const _HistorySkeleton(),
          error: (e, _) => AppErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(sentLogAllShardsProvider),
          ),
          data: (entries) {
            final filtered = applyHistoryFilters(entries, filters);
            return _HistoryBody(
              entries: entries,
              filtered: filtered,
              filters: filters,
              onLoadMore: () =>
                  ref.read(historyMaxShardsProvider.notifier).state = maxShards + 1,
            );
          },
        ),
      ),
    );
  }
}

class _HistoryBody extends ConsumerWidget {
  const _HistoryBody({
    required this.entries,
    required this.filtered,
    required this.filters,
    required this.onLoadMore,
  });

  final List<SentEntry> entries;
  final List<SentEntry> filtered;
  final HistoryFilters filters;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = <String>{for (final e in entries) e.profileName}.toList()..sort();
    final categories = <String>{for (final e in entries) e.categoryName}.toList()
      ..sort();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _FilterBar(
            filters: filters,
            profiles: profiles,
            categories: categories,
            onChanged: (next) =>
                ref.read(historyFiltersProvider.notifier).state = next,
          ),
        ),
        if (filtered.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: AppEmptyState(
              title: 'No matches',
              message: 'Try clearing filters or sending a new email.',
              icon: Icons.search_off,
            ),
          )
        else
          SliverList.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => SentEntryTile(entry: filtered[i]),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Center(
              child: TextButton(
                onPressed: onLoadMore,
                child: const Text('Load older sends'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.profiles,
    required this.categories,
    required this.onChanged,
  });

  final HistoryFilters filters;
  final List<String> profiles;
  final List<String> categories;
  final ValueChanged<HistoryFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search subject or hash prefix',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => onChanged(filters.copyWith(search: v)),
          ),
          const SizedBox(height: AppSpace.x3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final r in HistoryDateRange.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.x2),
                    child: ChoiceChip(
                      label: Text(r.label),
                      selected: filters.range == r,
                      onSelected: (_) =>
                          onChanged(filters.copyWith(range: r)),
                    ),
                  ),
                const SizedBox(width: AppSpace.x4),
                for (final p in profiles)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.x2),
                    child: FilterChip(
                      label: Text(p),
                      selected: filters.profile == p,
                      onSelected: (sel) => onChanged(
                        filters.copyWith(profile: sel ? p : null),
                      ),
                    ),
                  ),
                const SizedBox(width: AppSpace.x4),
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.x2),
                    child: FilterChip(
                      label: Text(c),
                      selected: filters.category == c,
                      onSelected: (sel) => onChanged(
                        filters.copyWith(category: sel ? c : null),
                      ),
                    ),
                  ),
                const SizedBox(width: AppSpace.x4),
                for (final cl in SentClient.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.x2),
                    child: FilterChip(
                      label: Text(cl == SentClient.extension ? 'Extension' : 'App'),
                      selected: filters.client == cl,
                      onSelected: (sel) => onChanged(
                        filters.copyWith(client: sel ? cl : null),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpace.x4),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.x3),
      itemBuilder: (_, __) => AppCard(
        child: Container(height: 48, color: c),
      ),
    );
  }
}
