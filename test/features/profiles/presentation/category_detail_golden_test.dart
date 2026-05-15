import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/features/profiles/presentation/category_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../_helpers/factories.dart';
import '../../../_helpers/golden_theme.dart';

Widget _harness(Brightness b, ProfileIndex idx) => ProviderScope(
      overrides: [
        profileIndexStreamProvider.overrideWith((ref) async* {
          yield idx;
        }),
      ],
      child: MaterialApp(
        theme: goldenTheme(b),
        home: const CategoryDetailScreen(profileId: 'p1', categoryId: 'c1'),
      ),
    );

ProfileIndex _idx() => indexWith([
      sampleProfile(categories: [
        sampleCategory(
          name: 'Senior',
          defaultResumeId: 'r1',
          resumes: [sampleResume()],
        ),
      ]),
    ]);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('category detail - light', (tester) async {
    await tester.pumpWidget(_harness(Brightness.light, _idx()));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/category_detail_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('category detail - dark', (tester) async {
    await tester.pumpWidget(_harness(Brightness.dark, _idx()));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/category_detail_dark.png'),
    );
  }, tags: ['golden']);
}
