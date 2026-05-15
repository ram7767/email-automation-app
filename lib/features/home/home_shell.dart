import 'package:email_automation/core/responsive/adaptive_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({required this.child, required this.location, super.key});

  final Widget child;
  final String location;

  static const _destinations = <AdaptiveDestination>[
    AdaptiveDestination(icon: Icons.folder_outlined, label: 'Profiles'),
    AdaptiveDestination(icon: Icons.dashboard_outlined, label: 'Dashboard'),
    AdaptiveDestination(icon: Icons.history, label: 'History'),
    AdaptiveDestination(icon: Icons.settings_outlined, label: 'Settings'),
  ];

  static const _routes = <String>[
    '/home/profiles',
    '/home/dashboard',
    '/home/history',
    '/home/settings',
  ];

  int get _currentIndex {
    for (var i = 0; i < _routes.length; i++) {
      if (location.startsWith(_routes[i])) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return AdaptiveScaffold(
      destinations: _destinations,
      currentIndex: _currentIndex,
      onSelect: (i) => context.go(_routes[i]),
      body: child,
    );
  }
}
