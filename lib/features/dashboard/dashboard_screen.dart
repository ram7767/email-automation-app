import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('EmailAutomation')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SectionTitle('Today'),
          _StatCard(label: 'Emails sent today', value: '—'),
          SizedBox(height: 24),
          _SectionTitle('This week'),
          _StatCard(label: 'Sent (last 7 days)', value: '—'),
          _StatCard(label: 'Most used profile', value: '—'),
          SizedBox(height: 24),
          _SectionTitle('Recent sends'),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Sent-mail history lands in Phase B4. The extension only sends; '
                'the full timeline lives here.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          title: Text(label),
          trailing: Text(value, style: Theme.of(context).textTheme.titleLarge),
        ),
      );
}
