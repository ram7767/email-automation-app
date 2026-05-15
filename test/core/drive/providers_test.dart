import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../_helpers/factories.dart';

void main() {
  test('CategoriesByProfileArgs equality + hashCode', () {
    const a = CategoriesByProfileArgs(profileId: 'p1');
    const b = CategoriesByProfileArgs(profileId: 'p1');
    const c = CategoriesByProfileArgs(profileId: 'p2');
    expect(a, b);
    expect(a, isNot(c));
    expect(a.hashCode, b.hashCode);
  });

  test('categoriesByProfileProvider returns categories from stream', () async {
    final container = ProviderContainer(overrides: [
      profileIndexStreamProvider.overrideWith((ref) async* {
        yield indexWith([
          sampleProfile(categories: [sampleCategory()]),
        ]);
      }),
    ]);
    addTearDown(container.dispose);
    // Wait for the stream to emit so the value is in cache.
    await container.read(profileIndexStreamProvider.future);
    final cats = container.read(
      categoriesByProfileProvider(const CategoriesByProfileArgs(profileId: 'p1')),
    );
    expect(cats, hasLength(1));
    expect(cats.first.id, 'c1');
  });

  test('categoriesByProfileProvider returns empty list while loading', () {
    final container = ProviderContainer(overrides: [
      profileIndexStreamProvider.overrideWith((ref) async* {
        // Keep loading
      }),
    ]);
    addTearDown(container.dispose);
    final cats = container.read(
      categoriesByProfileProvider(const CategoriesByProfileArgs(profileId: 'p1')),
    );
    expect(cats, isEmpty);
  });

  test('categoriesByProfileProvider returns empty list when no matching profile', () async {
    final container = ProviderContainer(overrides: [
      profileIndexStreamProvider.overrideWith((ref) async* {
        yield ProfileIndex(
          schemaVersion: 1,
          rootFolderId: 'r',
          updatedAt: '2026-05-15T00:00:00.000Z',
          profiles: const [],
        );
      }),
    ]);
    addTearDown(container.dispose);
    await container.read(profileIndexStreamProvider.future);
    final cats = container.read(
      categoriesByProfileProvider(const CategoriesByProfileArgs(profileId: 'missing')),
    );
    expect(cats, isEmpty);
  });
}
