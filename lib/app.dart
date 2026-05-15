import 'package:email_automation/core/theme/app_theme.dart';
import 'package:email_automation/features/auth/login_screen.dart';
import 'package:email_automation/features/dashboard/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class EmailAutomationApp extends ConsumerWidget {
  const EmailAutomationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/home', builder: (_, __) => const DashboardScreen()),
      ],
    );

    return MaterialApp.router(
      title: 'EmailAutomation',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
