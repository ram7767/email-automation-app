import 'package:email_automation/core/widgets/app_card.dart';
import 'package:email_automation/core/widgets/app_empty_state.dart';
import 'package:email_automation/core/widgets/app_error_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppCard renders child and handles tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AppCard(onTap: () => tapped = true, child: const Text('hi')),
      ),
    ));
    expect(find.text('hi'), findsOneWidget);
    await tester.tap(find.text('hi'));
    expect(tapped, isTrue);
  });

  testWidgets('AppEmptyState renders title, message, action', (tester) async {
    var pressed = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AppEmptyState(
          title: 'Nothing',
          message: 'add something',
          actionLabel: 'Add',
          onAction: () => pressed = true,
        ),
      ),
    ));
    expect(find.text('Nothing'), findsOneWidget);
    expect(find.text('add something'), findsOneWidget);
    await tester.tap(find.text('Add'));
    expect(pressed, isTrue);
  });

  testWidgets('AppErrorState renders message + retry', (tester) async {
    var retried = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AppErrorState(message: 'oops', onRetry: () => retried = true),
      ),
    ));
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
