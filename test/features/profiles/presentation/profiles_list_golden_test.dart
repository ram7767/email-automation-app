import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/features/profiles/presentation/profiles_list_screen.dart';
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
        home: const ProfilesListScreen(),
      ),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('profiles list - light - data state', (tester) async {
    final idx = indexWith([
      sampleProfile(name: 'Flutter', categories: [sampleCategory()]),
      sampleProfile(id: 'p2', name: 'Backend'),
    ]);
    await tester.pumpWidget(_harness(Brightness.light, idx));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/profiles_list_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('profiles list - dark - data state', (tester) async {
    final idx = indexWith([
      sampleProfile(name: 'Flutter', categories: [sampleCategory()]),
      sampleProfile(id: 'p2', name: 'Backend'),
    ]);
    await tester.pumpWidget(_harness(Brightness.dark, idx));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/profiles_list_dark.png'),
    );
  }, tags: ['golden']);
}
