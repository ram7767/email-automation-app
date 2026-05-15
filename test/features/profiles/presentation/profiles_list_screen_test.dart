import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/features/profiles/presentation/profiles_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../_helpers/factories.dart';

void main() {
  Widget pump(AsyncValue<ProfileIndex> value) {
    return ProviderScope(
      overrides: [
        profileIndexStreamProvider.overrideWith((ref) {
          if (value is AsyncData<ProfileIndex>) return Stream.value(value.value);
          if (value is AsyncError<ProfileIndex>) {
            return Stream<ProfileIndex>.error(value.error, value.stackTrace);
          }
          return const Stream<ProfileIndex>.empty();
        }),
      ],
      child: const MaterialApp(home: ProfilesListScreen()),
    );
  }

  testWidgets('renders empty state with action when no profiles', (tester) async {
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(emptyIndex())));
    await tester.pump();
    expect(find.text('No profiles yet'), findsOneWidget);
    expect(find.text('Create profile'), findsOneWidget);
  });

  testWidgets('renders error state with try again button', (tester) async {
    await tester.pumpWidget(pump(AsyncError<ProfileIndex>(StateError('boom'), StackTrace.current)));
    await tester.pump();
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('renders profile tiles for data state', (tester) async {
    final idx = indexWith([
      sampleProfile(name: 'Flutter', categories: [sampleCategory()]),
      sampleProfile(id: 'p2', name: 'Backend'),
    ]);
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(idx)));
    await tester.pump();
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Backend'), findsOneWidget);
    expect(find.text('1 category'), findsOneWidget);
    expect(find.text('0 categories'), findsOneWidget);
  });
}
