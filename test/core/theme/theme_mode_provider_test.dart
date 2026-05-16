import 'package:email_automation/core/theme/theme_mode_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _flushAsyncBuild() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('themeModeProvider', () {
    test('defaults to ThemeMode.system when no value persisted', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.system);
      await _flushAsyncBuild();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('hydrates ThemeMode.dark from SharedPreferences on build', () async {
      SharedPreferences.setMockInitialValues({
        'settings.theme_mode': 'dark',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Initial synchronous build returns system, then async load hydrates.
      container.read(themeModeProvider);
      await _flushAsyncBuild();
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    test('hydrates ThemeMode.light from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'settings.theme_mode': 'light',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(themeModeProvider);
      await _flushAsyncBuild();
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('set persists value to SharedPreferences and updates state', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('settings.theme_mode'), 'dark');

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
      expect(prefs.getString('settings.theme_mode'), 'light');

      await container.read(themeModeProvider.notifier).set(ThemeMode.system);
      expect(container.read(themeModeProvider), ThemeMode.system);
      expect(prefs.getString('settings.theme_mode'), 'system');
    });

    test('unknown persisted value falls back to system', () async {
      SharedPreferences.setMockInitialValues({
        'settings.theme_mode': 'banana',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(themeModeProvider);
      await _flushAsyncBuild();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });
  });
}
