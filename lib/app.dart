import 'package:dynamic_color/dynamic_color.dart';
import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/theme/app_theme.dart';
import 'package:email_automation/core/theme/theme_mode_provider.dart';
import 'package:email_automation/features/auth/login_screen.dart';
import 'package:email_automation/features/dashboard/dashboard_screen.dart';
import 'package:email_automation/features/history/history_screen.dart';
import 'package:email_automation/features/home/home_shell.dart';
import 'package:email_automation/features/profiles/presentation/categories_list_screen.dart';
import 'package:email_automation/features/profiles/presentation/category_detail_screen.dart';
import 'package:email_automation/features/profiles/presentation/profiles_list_screen.dart';
import 'package:email_automation/features/send/compose_screen.dart';
import 'package:email_automation/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class EmailAutomationApp extends ConsumerWidget {
  const EmailAutomationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final themeMode = ref.watch(themeModeProvider);
    final useDynamicColor = ref.watch(useDynamicColorProvider);

    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: _AuthRefresh(ref),
      redirect: (context, state) {
        final status = authState.maybeWhen(data: (s) => s.status, orElse: () => AuthStatus.unknown);
        if (status == AuthStatus.unknown) return null;
        final atLogin = state.matchedLocation == '/login';
        if (status == AuthStatus.signedOut && !atLogin) return '/login';
        if (status == AuthStatus.signedIn && (atLogin || state.matchedLocation == '/' || state.matchedLocation == '/home')) {
          return '/home/profiles';
        }
        return null;
      },
      routes: [
        GoRoute(path: '/', redirect: (_, __) => '/login'),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        ShellRoute(
          builder: (context, state, child) => HomeShell(location: state.matchedLocation, child: child),
          routes: [
            GoRoute(
              path: '/home/profiles',
              builder: (_, __) => const ProfilesListScreen(),
              routes: [
                GoRoute(
                  path: ':profileId',
                  builder: (_, s) => CategoriesListScreen(profileId: s.pathParameters['profileId']!),
                  routes: [
                    GoRoute(
                      path: 'categories/:categoryId',
                      builder: (_, s) => CategoryDetailScreen(
                        profileId: s.pathParameters['profileId']!,
                        categoryId: s.pathParameters['categoryId']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(path: '/home/dashboard', builder: (_, __) => const DashboardScreen()),
            GoRoute(path: '/home/history', builder: (_, __) => const HistoryScreen()),
            GoRoute(path: '/home/send', builder: (_, __) => const ComposeScreen()),
            GoRoute(path: '/home/settings', builder: (_, __) => const SettingsScreen()),
          ],
        ),
      ],
    );

    Widget buildApp(ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
      return MaterialApp.router(
        title: 'EmailAutomation',
        theme: AppTheme.light(dynamicScheme: lightDynamic),
        darkTheme: AppTheme.dark(dynamicScheme: darkDynamic),
        themeMode: themeMode,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
      );
    }

    if (!useDynamicColor) {
      return buildApp(null, null);
    }
    return DynamicColorBuilder(
      builder: buildApp,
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
