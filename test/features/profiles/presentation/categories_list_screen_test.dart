import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/features/profiles/presentation/categories_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../_helpers/factories.dart';

void main() {
  Widget pump(AsyncValue<ProfileIndex> value, {String profileId = 'p1'}) {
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
      child: MaterialApp(home: CategoriesListScreen(profileId: profileId)),
    );
  }

  testWidgets('empty state when profile has no categories', (tester) async {
    final idx = indexWith([sampleProfile()]);
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(idx)));
    await tester.pump();
    expect(find.text('No categories'), findsOneWidget);
    expect(find.text('Create category'), findsOneWidget);
  });

  testWidgets('shows category tile when profile has categories', (tester) async {
    final idx = indexWith([
      sampleProfile(categories: [sampleCategory(name: 'Senior')]),
    ]);
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(idx)));
    await tester.pump();
    expect(find.text('Senior'), findsOneWidget);
    expect(find.text('0 resumes'), findsOneWidget);
  });

  testWidgets('shows error state on async error', (tester) async {
    await tester.pumpWidget(pump(AsyncError<ProfileIndex>(StateError('e'), StackTrace.current)));
    await tester.pump();
    expect(find.text('Something went wrong'), findsOneWidget);
  });
}
