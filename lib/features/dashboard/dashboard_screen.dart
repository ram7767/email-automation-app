import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:email_automation/core/widgets/app_empty_state.dart';
import 'package:email_automation/core/widgets/app_error_state.dart';
import 'package:email_automation/core/widgets/relative_time.dart';
import 'package:email_automation/features/dashboard/install_extension_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/home/send'),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Compose'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(sentLogStreamProvider),
        child: statsAsync.when(
          loading: () => const _DashboardSkeleton(),
          error: (e, _) => AppErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(sentLogStreamProvider),
          ),
          data: (stats) {
            if (stats.total == 0) {
              return ListView(
                padding: const EdgeInsets.all(AppSpace.x4),
                children: const [
                  InstallExtensionCard(),
                  SizedBox(height: 96),
                  AppEmptyState(
                    title: 'No sends yet',
                    message:
                        'When you or the extension send an email, it will show up here.',
                    icon: Icons.outbox_outlined,
                  ),
                ],
              );
            }
            return _DashboardBody(stats: stats);
          },
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.x4),
      children: [
        const InstallExtensionCard(),
        _SummaryRow(stats: stats),
        const SizedBox(height: AppSpace.x6),
        const _SectionTitle('By profile'),
        const SizedBox(height: AppSpace.x3),
        _BarList(data: stats.byProfile),
        const SizedBox(height: AppSpace.x6),
        const _SectionTitle('By category'),
        const SizedBox(height: AppSpace.x3),
        _BarList(data: stats.byCategory),
        const SizedBox(height: AppSpace.x6),
        const _RecentHeader(),
        const SizedBox(height: AppSpace.x3),
        _RecentList(entries: stats.recent),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _StatTile(label: 'Today', value: stats.today),
      _StatTile(label: 'Last 7 days', value: stats.last7Days),
      _StatTile(label: 'All time', value: stats.total),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final stack = constraints.maxWidth < 480;
      if (stack) {
        return Column(
          children: [
            for (final c in cards)
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.x3), child: c),
          ],
        );
      }
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: AppSpace.x3),
          ],
        ],
      );
    });
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: AppSpace.x2),
          Text('$value', style: theme.textTheme.headlineMedium),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleLarge);
}

class _BarList extends StatelessWidget {
  const _BarList({required this.data});
  final Map<String, int> data;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return Text(
        'No data yet.',
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: AppColors.textMuted),
      );
    }
    final maxValue = data.values.fold<int>(0, (a, b) => a > b ? a : b);
    return AppCard(
      child: Column(
        children: [
          for (final entry in data.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
              child: _BarRow(
                label: entry.key,
                value: entry.value,
                fraction: maxValue == 0 ? 0 : entry.value / maxValue,
              ),
            ),
        ],
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.fraction,
  });
  final String label;
  final int value;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpace.x2),
            Text('$value', style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
        const SizedBox(height: AppSpace.x1),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}

class _RecentHeader extends StatelessWidget {
  const _RecentHeader();
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const _SectionTitle('Recent sends'),
        TextButton(
          onPressed: () => context.go('/home/history'),
          child: const Text('View all'),
        ),
      ],
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.entries});
  final List<SentEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Text(
        'Nothing sent yet.',
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: AppColors.textMuted),
      );
    }
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            SentEntryTile(entry: entries[i]),
            if (i < entries.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class SentEntryTile extends StatelessWidget {
  const SentEntryTile({required this.entry, super.key});
  final SentEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clientLabel = entry.client == SentClient.extension ? 'Extension' : 'App';
    return Padding(
      padding: const EdgeInsets.all(AppSpace.x3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.subject ?? '(no subject)',
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpace.x1),
                Text(
                  '${entry.profileName} · ${entry.categoryName}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.x3),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatRelativeTime(entry.sentAtUtc),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: AppSpace.x1),
              _ClientBadge(label: clientLabel),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientBadge extends StatelessWidget {
  const _ClientBadge({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.x2, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(label, style: theme.textTheme.labelSmall),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double height) => Container(
          height: height,
          margin: const EdgeInsets.only(bottom: AppSpace.x3),
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        );
    return ListView(
      padding: const EdgeInsets.all(AppSpace.x4),
      children: [
        block(96),
        block(160),
        block(160),
        block(220),
      ],
    );
  }
}
