import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_button.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncAuth = ref.watch(authStateProvider);
    final email = asyncAuth.maybeWhen(data: (s) => s.email, orElse: () => null);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpace.x2),
                Text(email ?? 'Not signed in'),
                const SizedBox(height: AppSpace.x4),
                AppButton(
                  label: 'Sign out',
                  variant: AppButtonVariant.danger,
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
