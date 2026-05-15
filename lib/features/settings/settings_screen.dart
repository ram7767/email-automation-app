import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/install/install_card_prefs.dart';
import 'package:email_automation/core/install/install_url_builder.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:email_automation/core/theme/theme_mode_provider.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_button.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _privacyUrl =
    'https://github.com/ram7767/email-automation-extension/blob/main/PRIVACY.md';
const _repoUrl = 'https://github.com/ram7767/email-automation-extension';
const _extensionPublished = false;

final _packageInfoProvider = FutureProvider<PackageInfo>((_) async {
  return PackageInfo.fromPlatform();
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: const [
          _AccountSection(),
          SizedBox(height: AppSpace.x4),
          _AppearanceSection(),
          SizedBox(height: AppSpace.x4),
          _ExtensionSection(),
          SizedBox(height: AppSpace.x4),
          _DataSection(),
          SizedBox(height: AppSpace.x4),
          _AboutSection(),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x2),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncAuth = ref.watch(authStateProvider);
    final state = asyncAuth.maybeWhen(data: (s) => s, orElse: () => null);
    final email = state?.email ?? 'Not signed in';
    final name = state?.displayName;
    final photoUrl = state?.photoUrl;
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Account'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundImage:
                    (photoUrl != null && photoUrl.isNotEmpty) ? NetworkImage(photoUrl) : null,
                child: (photoUrl == null || photoUrl.isEmpty)
                    ? const Icon(Icons.person_outline)
                    : null,
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name != null && name.isNotEmpty)
                      Text(name, style: theme.textTheme.titleMedium),
                    Text(
                      email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: 'Sign out',
              variant: AppButtonVariant.danger,
              icon: Icons.logout,
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final useDynamic = ref.watch(useDynamicColorProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Appearance'),
          Text('Theme', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpace.x2),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('System'),
                icon: Icon(Icons.brightness_auto_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Light'),
                icon: Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Dark'),
                icon: Icon(Icons.dark_mode_outlined),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (sel) =>
                ref.read(themeModeProvider.notifier).set(sel.first),
          ),
          const SizedBox(height: AppSpace.x4),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use Material You dynamic colors'),
            subtitle: const Text(
              'Pick accent colors from your wallpaper (Android 12+).',
            ),
            value: useDynamic,
            onChanged: (v) =>
                ref.read(useDynamicColorProvider.notifier).set(v),
          ),
        ],
      ),
    );
  }
}

class _ExtensionSection extends ConsumerWidget {
  const _ExtensionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(installCardDismissedProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Browser extension'),
          Text(
            'Install the Chrome extension to send emails from your laptop. '
            'It writes to the same Drive folder so the dashboard stays in sync.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
          ),
          const SizedBox(height: AppSpace.x4),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: 'Install extension',
              icon: Icons.open_in_new,
              onPressed: () => _openInstallUrl(context),
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show install card on dashboard'),
            value: !dismissed,
            onChanged: (v) {
              final notifier = ref.read(installCardDismissedProvider.notifier);
              if (v) {
                notifier.reset();
              } else {
                notifier.dismiss();
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openInstallUrl(BuildContext context) async {
    final url = buildExtensionInstallUrl(
      extensionPublished: _extensionPublished,
      extensionId: defaultExtensionId,
      githubReleasesUrl: defaultGithubReleasesUrl,
    );
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open browser')),
      );
    }
  }
}

class _DataSection extends ConsumerWidget {
  const _DataSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(driveBootstrapProvider);
    final rootId = bootstrap.maybeWhen(
      data: (b) => b.rootFolderId,
      orElse: () => null,
    );
    final canOpenDrive = rootId != null && rootId.isNotEmpty;

    final openButton = AppButton(
      label: 'Open Drive folder',
      icon: Icons.folder_open_outlined,
      onPressed: canOpenDrive ? () => _openDrive(context, rootId) : null,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Data'),
          if (canOpenDrive)
            Align(alignment: Alignment.centerLeft, child: openButton)
          else
            Tooltip(
              message: 'Drive folder will be available after the first sync.',
              child: Align(alignment: Alignment.centerLeft, child: openButton),
            ),
          const SizedBox(height: AppSpace.x3),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: 'Refresh from Drive',
              variant: AppButtonVariant.ghost,
              icon: Icons.refresh,
              onPressed: () {
                ref
                  ..invalidate(profileIndexStreamProvider)
                  ..invalidate(sentLogStreamProvider);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openDrive(BuildContext context, String rootFolderId) async {
    final uri = Uri.parse('https://drive.google.com/drive/folders/$rootFolderId');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Drive')),
      );
    }
  }
}

class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final infoAsync = ref.watch(_packageInfoProvider);
    final version = infoAsync.maybeWhen(
      data: (i) => '${i.version}+${i.buildNumber}',
      orElse: () => '—',
    );
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('About'),
          Row(
            children: [
              const Icon(Icons.info_outline, size: 20),
              const SizedBox(width: AppSpace.x2),
              Text('Version', style: theme.textTheme.bodyLarge),
              const Spacer(),
              Text(version,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  )),
            ],
          ),
          const Divider(height: AppSpace.x6),
          const _LinkRow(
            icon: Icons.privacy_tip_outlined,
            label: 'Privacy policy',
            url: _privacyUrl,
          ),
          const SizedBox(height: AppSpace.x2),
          const _LinkRow(
            icon: Icons.code,
            label: 'Source code',
            url: _repoUrl,
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.url,
  });

  final IconData icon;
  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        final ok = await launchUrl(Uri.parse(url),
            mode: LaunchMode.externalApplication);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not open $label')),
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: AppSpace.x2),
            Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
            const Icon(Icons.open_in_new, size: 16),
          ],
        ),
      ),
    );
  }
}
