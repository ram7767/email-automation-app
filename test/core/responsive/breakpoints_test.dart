import 'package:email_automation/core/responsive/adaptive_scaffold.dart';
import 'package:email_automation/core/responsive/breakpoints.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Breakpoints.sizeFor', () {
    test('classifies widths into Material 3 buckets', () {
      expect(Breakpoints.sizeFor(360), WindowSize.compact);
      expect(Breakpoints.sizeFor(700), WindowSize.medium);
      expect(Breakpoints.sizeFor(900), WindowSize.expanded);
      expect(Breakpoints.sizeFor(1300), WindowSize.large);
      expect(Breakpoints.sizeFor(1800), WindowSize.extraLarge);
    });
  });

  Widget wrap(Size size) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: AdaptiveScaffold(
            destinations: const [
              AdaptiveDestination(icon: Icons.folder, label: 'Profiles'),
              AdaptiveDestination(icon: Icons.dashboard, label: 'Dashboard'),
            ],
            currentIndex: 0,
            onSelect: (_) {},
            body: const Text('content'),
          ),
        ),
      );

  testWidgets('AdaptiveScaffold uses NavigationBar at compact width', (tester) async {
    await tester.pumpWidget(wrap(const Size(400, 800)));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('AdaptiveScaffold uses NavigationRail at medium width', (tester) async {
    await tester.pumpWidget(wrap(const Size(900, 800)));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
