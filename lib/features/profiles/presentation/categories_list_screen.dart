import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_button.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:email_automation/core/widgets/app_empty_state.dart';
import 'package:email_automation/core/widgets/async_view.dart';
import 'package:email_automation/features/profiles/notifiers/profiles_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CategoriesListScreen extends ConsumerWidget {
  const CategoriesListScreen({required this.profileId, super.key});
  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncIdx = ref.watch(profileIndexStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home/profiles'),
          tooltip: 'Back to profiles',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateCategory(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New category'),
      ),
      body: AsyncView<ProfileIndex>(
        value: asyncIdx,
        emptyWhen: (idx) {
          final p = _findProfile(idx);
          return p == null || p.categories.isEmpty;
        },
        empty: () => AppEmptyState(
          title: 'No categories',
          message: 'Categories group resumes and templates by job type.',
          icon: Icons.category_outlined,
          actionLabel: 'Create category',
          onAction: () => _showCreateCategory(context, ref),
        ),
        onRetry: () => ref.invalidate(profileIndexStreamProvider),
        data: (idx) {
          final profile = _findProfile(idx);
          if (profile == null) {
            return const AppEmptyState(
              title: 'Profile gone',
              message: 'This profile was removed on another device.',
              icon: Icons.warning_amber,
            );
          }
          return _CategoriesList(profile: profile);
        },
      ),
    );
  }

  Profile? _findProfile(ProfileIndex idx) {
    for (final p in idx.profiles) {
      if (p.id == profileId) return p;
    }
    return null;
  }

  Future<void> _showCreateCategory(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _CategoryDialog(),
    );
    if (name == null || name.isEmpty) return;
    try {
      await ref
          .read(profilesNotifierProvider.notifier)
          .createCategory(profileId: profileId, name: name);
    } on Object catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not create category: $e')));
    }
  }
}

class _CategoriesList extends StatelessWidget {
  const _CategoriesList({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpace.x4, AppSpace.x4, AppSpace.x4, AppSpace.x8 * 2),
      itemCount: profile.categories.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.x3),
      itemBuilder: (_, i) => _CategoryTile(profileId: profile.id, category: profile.categories[i]),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.profileId, required this.category});
  final String profileId;
  final Category category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: () => context.go('/home/profiles/$profileId/categories/${category.id}'),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: theme.colorScheme.secondaryContainer,
            child: Icon(Icons.work_outline, color: theme.colorScheme.onSecondaryContainer),
          ),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpace.x1),
                Text(
                  '${category.resumes.length} resume${category.resumes.length == 1 ? "" : "s"}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog();
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _ctrl = TextEditingController();
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create category'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Category name'),
        onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
      ),
      actions: [
        AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: 'Create',
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
        ),
      ],
    );
  }
}
