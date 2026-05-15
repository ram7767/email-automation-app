import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:email_automation/features/auth/login_screen.dart';

void main() {
  testWidgets('LoginScreen renders title and CTA', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('EmailAutomation'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
  });
}
