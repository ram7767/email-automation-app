import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/auth/token_store.dart';
import 'package:email_automation/features/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTokenStore implements TokenStore {
  String? _a;
  String? _i;
  @override
  Future<String?> readAccessToken() async => _a;
  @override
  Future<String?> readIdToken() async => _i;
  @override
  Future<void> writeAccessToken(String token) async => _a = token;
  @override
  Future<void> writeIdToken(String token) async => _i = token;
  @override
  Future<void> clear() async {
    _a = null;
    _i = null;
  }
}

void main() {
  testWidgets('LoginScreen renders title, CTA, and scope notice', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            AuthRepository(tokenStore: _MemoryTokenStore()),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('EmailAutomation'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.textContaining('drive.file'), findsOneWidget);
  });
}
