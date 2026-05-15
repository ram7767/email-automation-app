import 'package:email_automation/core/widgets/async_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(AsyncValue<int> v, {bool Function(int)? emptyWhen, Widget Function()? empty}) {
    return MaterialApp(
      home: Scaffold(
        body: AsyncView<int>(
          value: v,
          data: (d) => Text('value=$d'),
          emptyWhen: emptyWhen,
          empty: empty,
          onRetry: () {},
        ),
      ),
    );
  }

  testWidgets('loading state shows skeleton placeholder', (tester) async {
    await tester.pumpWidget(app(const AsyncValue<int>.loading()));
    await tester.pump();
    expect(find.byType(ListView), findsOneWidget);
  });

  testWidgets('error state shows error widget with retry', (tester) async {
    await tester.pumpWidget(app(AsyncError<int>('boom', StackTrace.current)));
    await tester.pump();
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('data state renders builder output', (tester) async {
    await tester.pumpWidget(app(const AsyncData(7)));
    await tester.pump();
    expect(find.text('value=7'), findsOneWidget);
  });

  testWidgets('emptyWhen returning true uses empty widget', (tester) async {
    await tester.pumpWidget(app(
      const AsyncData(0),
      emptyWhen: (v) => v == 0,
    ));
    await tester.pump();
    expect(find.text('Nothing here yet'), findsOneWidget);
  });
}
