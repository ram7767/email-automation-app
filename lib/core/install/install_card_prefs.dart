import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const installCardDismissedKey = 'dashboard.install_card_dismissed';

class InstallCardDismissedNotifier extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getBool(installCardDismissedKey) ?? false;
    if (value != state) state = value;
  }

  Future<void> dismiss() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(installCardDismissedKey, true);
  }

  Future<void> reset() async {
    state = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(installCardDismissedKey, false);
  }
}

final installCardDismissedProvider =
    NotifierProvider<InstallCardDismissedNotifier, bool>(
  InstallCardDismissedNotifier.new,
);
