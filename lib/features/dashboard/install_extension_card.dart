import 'package:email_automation/core/install/install_card_prefs.dart';
import 'package:email_automation/core/install/install_url_builder.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_button.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

const _extensionPublished = false;

class InstallExtensionCard extends ConsumerWidget {
  const InstallExtensionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(installCardDismissedProvider);
    if (dismissed) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x4),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.extension_outlined,
                    size: 28, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpace.x3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Send from your laptop too',
                          style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppSpace.x1),
                      Text(
                        'Install the Chrome extension to send emails from any '
                        'desktop browser. Both clients share the same Drive '
                        'folder so your sent log stays in sync.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      ref.read(installCardDismissedProvider.notifier).dismiss(),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x4),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                label: 'Install',
                icon: Icons.open_in_new,
                onPressed: () => _launch(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launch(BuildContext context) async {
    final url = buildExtensionInstallUrl(
      extensionPublished: _extensionPublished,
      extensionId: defaultExtensionId,
      githubReleasesUrl: defaultGithubReleasesUrl,
    );
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open browser')),
      );
    }
  }
}
