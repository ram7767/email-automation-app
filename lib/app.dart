import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/providers.dart';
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
    final authState = ref.watch(authStateProvider);

    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: _AuthRefresh(ref),
      redirect: (context, state) {
        final status = authState.maybeWhen(data: (s) => s.status, orElse: () => AuthStatus.unknown);
        if (status == AuthStatus.unknown) return null;
        final atLogin = state.matchedLocation == '/login';
        if (status == AuthStatus.signedOut && !atLogin) return '/login';
        if (status == AuthStatus.signedIn && atLogin) return '/home';
        return null;
      },
      routes: [
        GoRoute(path: '/', redirect: (_, __) => '/login'),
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

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(WidgetRef ref) {
    _sub = ref.listenManual<AsyncValue<AuthState>>(
      authStateProvider,
      (_, __) => notifyListeners(),
    );
  }
  late final ProviderSubscription<AsyncValue<AuthState>> _sub;
  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}
