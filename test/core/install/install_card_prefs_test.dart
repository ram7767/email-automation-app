import 'package:email_automation/core/install/install_card_prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _flushAsyncBuild() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('installCardDismissedProvider', () {
    test('defaults to false when no value persisted', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(installCardDismissedProvider), false);
      await _flushAsyncBuild();
      expect(container.read(installCardDismissedProvider), false);
    });

    test('hydrates true from SharedPreferences on build', () async {
      SharedPreferences.setMockInitialValues({
        installCardDismissedKey: true,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(installCardDismissedProvider);
      await _flushAsyncBuild();
      expect(container.read(installCardDismissedProvider), true);
    });

    test('dismiss persists true and updates state', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(installCardDismissedProvider.notifier).dismiss();
      expect(container.read(installCardDismissedProvider), true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(installCardDismissedKey), true);
    });

    test('reset persists false and updates state', () async {
      SharedPreferences.setMockInitialValues({
        installCardDismissedKey: true,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(installCardDismissedProvider.notifier).reset();
      expect(container.read(installCardDismissedProvider), false);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(installCardDismissedKey), false);
    });
  });
}
