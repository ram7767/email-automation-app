import 'package:email_automation/core/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _flushAsyncBuild() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('useDynamicColorProvider', () {
    test('defaults to true when no value persisted', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(useDynamicColorProvider), true);
      await _flushAsyncBuild();
      expect(container.read(useDynamicColorProvider), true);
    });

    test('hydrates false from SharedPreferences on build', () async {
      SharedPreferences.setMockInitialValues({
        'settings.use_dynamic_color': false,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(useDynamicColorProvider);
      await _flushAsyncBuild();
      expect(container.read(useDynamicColorProvider), false);
    });

    test('set persists toggle to SharedPreferences and updates state',
        () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(useDynamicColorProvider.notifier).set(false);
      expect(container.read(useDynamicColorProvider), false);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('settings.use_dynamic_color'), false);

      await container.read(useDynamicColorProvider.notifier).set(true);
      expect(container.read(useDynamicColorProvider), true);
      expect(prefs.getBool('settings.use_dynamic_color'), true);
    });
  });
}
