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

class ProfilesListScreen extends ConsumerWidget {
  const ProfilesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncIdx = ref.watch(profileIndexStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profiles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateProfile(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New profile'),
      ),
      body: AsyncView<ProfileIndex>(
        value: asyncIdx,
        emptyWhen: (i) => i.profiles.isEmpty,
        empty: () => AppEmptyState(
          title: 'No profiles yet',
          message: 'Create one to start sending tailored job applications.',
          icon: Icons.folder_open,
          actionLabel: 'Create profile',
          onAction: () => _showCreateProfile(context, ref),
        ),
        onRetry: () => ref.invalidate(profileIndexStreamProvider),
        data: (idx) => _ProfilesList(profiles: idx.profiles),
      ),
    );
  }

  Future<void> _showCreateProfile(BuildContext context, WidgetRef ref) async {
    final name = await _NameDialog.show(
      context,
      title: 'Create profile',
      hint: 'Profile name',
    );
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(profilesNotifierProvider.notifier).createProfile(name);
    } on Object catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not create profile: $e')));
    }
  }
}

class _ProfilesList extends StatelessWidget {
  const _ProfilesList({required this.profiles});
  final List<Profile> profiles;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpace.x4, AppSpace.x4, AppSpace.x4, AppSpace.x8 * 2),
      itemCount: profiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.x3),
      itemBuilder: (_, i) => _ProfileTile(profile: profiles[i]),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: () => context.go('/home/profiles/${profile.id}'),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(Icons.folder_outlined, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profile.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpace.x1),
                Text(
                  '${profile.categories.length} categor${profile.categories.length == 1 ? "y" : "ies"}',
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

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.hint, this.initial = ''});
  final String title;
  final String hint;
  final String initial;

  static Future<String?> show(BuildContext context,
      {required String title, required String hint, String initial = ''}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: title, hint: hint, initial: initial),
    );
  }

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hint),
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
