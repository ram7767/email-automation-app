import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/features/profiles/presentation/category_detail_screen.dart';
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
      child: const MaterialApp(
        home: CategoryDetailScreen(profileId: 'p1', categoryId: 'c1'),
      ),
    );
  }

  testWidgets('renders sections with empty resume notice', (tester) async {
    final idx = indexWith([
      sampleProfile(categories: [sampleCategory(name: 'Senior')]),
    ]);
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(idx)));
    await tester.pump();
    expect(find.text('Senior'), findsOneWidget);
    expect(find.text('Resumes'), findsOneWidget);
    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Email template'), findsOneWidget);
    expect(find.text('No resumes uploaded yet.'), findsOneWidget);
  });

  testWidgets('renders resume rows with default star', (tester) async {
    final cat = sampleCategory(
      defaultResumeId: 'r1',
      resumes: [sampleResume()],
    );
    final idx = indexWith([sampleProfile(categories: [cat])]);
    await tester.pumpWidget(pump(AsyncData<ProfileIndex>(idx)));
    await tester.pump();
    expect(find.text('resume.pdf'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('error state on async error', (tester) async {
    await tester.pumpWidget(pump(AsyncError<ProfileIndex>(StateError('e'), StackTrace.current)));
    await tester.pump();
    expect(find.text('Something went wrong'), findsOneWidget);
  });

  testWidgets('extractSubject parses YAML frontmatter Subject: header', (tester) async {
    expect(
      extractSubject('---\nsubject: Hello there\n---\n\nbody'),
      'Hello there',
    );
    expect(extractSubject('no frontmatter'), isNull);
    expect(extractSubject('---\nfoo: bar\n---\n'), isNull);
  });
}
