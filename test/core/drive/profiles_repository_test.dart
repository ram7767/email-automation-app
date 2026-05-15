import 'dart:async';
import 'dart:typed_data';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/profiles_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../_helpers/factories.dart';

class _MockClient extends Mock implements DriveClient {}

void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(Duration.zero);
  });

  late _MockClient client;
  late ProfilesRepository repo;

  BootstrappedDrive bootstrapResult({ProfileIndex? idx}) => BootstrappedDrive(
        rootFolderId: 'root_id',
        profilesIndex: idx ?? emptyIndex(),
        profilesIndexFileId: 'idx_id',
        profilesIndexEtag: 'W/"1"',
        profilesFolderId: 'profiles_id',
      );

  setUp(() {
    client = _MockClient();
    repo = ProfilesRepository(client);
    when(() => client.cachedIndex).thenReturn(IndexWithEtag(index: emptyIndex(), etag: 'W/"1"'));
  });

  group('bootstrap + read', () {
    test('ensureBootstrap calls ensureRoot once', () async {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());
      await repo.ensureBootstrap();
      await repo.ensureBootstrap();
      verify(() => client.ensureRoot()).called(1);
      expect(repo.cached!.profiles, isEmpty);
    });

    test('read(force: true) re-reads from client', () async {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());
      when(() => client.readProfileIndex())
          .thenAnswer((_) async => IndexWithEtag(index: indexWith([sampleProfile()]), etag: 'W/"2"'));
      await repo.ensureBootstrap();
      final r = await repo.read(force: true);
      expect(r.profiles.length, 1);
    });

    test('categoriesByProfile returns categories from cached index', () async {
      when(() => client.ensureRoot()).thenAnswer(
        (_) async => bootstrapResult(
          idx: indexWith([
            sampleProfile(categories: [sampleCategory()]),
          ]),
        ),
      );
      await repo.ensureBootstrap();
      final cats = repo.categoriesByProfile('p1');
      expect(cats, isNotEmpty);
      expect(cats.first.id, 'c1');
    });
  });

  group('mutations forward to client', () {
    setUp(() {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());
    });

    test('createProfile delegates and updates cache', () async {
      when(() => client.createProfile('Flutter')).thenAnswer((_) async => sampleProfile());
      when(() => client.cachedIndex)
          .thenReturn(IndexWithEtag(index: indexWith([sampleProfile()]), etag: 'W/"2"'));
      final p = await repo.createProfile('Flutter');
      expect(p.id, 'p1');
      verify(() => client.createProfile('Flutter')).called(1);
      expect(repo.cached!.profiles.length, 1);
    });

    test('createCategory delegates with named args', () async {
      when(() => client.createCategory(profileId: 'p1', name: 'Senior'))
          .thenAnswer((_) async => sampleCategory());
      final c = await repo.createCategory(profileId: 'p1', name: 'Senior');
      expect(c.name, 'Senior Engineer');
    });

    test('uploadResume / deleteResume / setDefault delegate', () async {
      when(() => client.uploadResume(
            categoryId: any(named: 'categoryId'),
            bytes: any(named: 'bytes'),
            filename: any(named: 'filename'),
            mimeType: any(named: 'mimeType'),
          )).thenAnswer((_) async => sampleResume());
      when(() => client.deleteResume(categoryId: any(named: 'categoryId'), resumeId: any(named: 'resumeId')))
          .thenAnswer((_) async {});
      when(() => client.setDefaultResume(
              categoryId: any(named: 'categoryId'), resumeId: any(named: 'resumeId')))
          .thenAnswer((_) async {});

      await repo.uploadResume(
        categoryId: 'c1',
        bytes: Uint8List.fromList([1, 2]),
        filename: 'a.pdf',
        mimeType: 'application/pdf',
      );
      await repo.deleteResume(categoryId: 'c1', resumeId: 'r1');
      await repo.setDefaultResume(categoryId: 'c1', resumeId: 'r1');

      verify(() => client.uploadResume(
            categoryId: 'c1',
            bytes: any(named: 'bytes'),
            filename: 'a.pdf',
            mimeType: 'application/pdf',
          )).called(1);
      verify(() => client.deleteResume(categoryId: 'c1', resumeId: 'r1')).called(1);
      verify(() => client.setDefaultResume(categoryId: 'c1', resumeId: 'r1')).called(1);
    });

    test('updateDescription / updateTemplate delegate', () async {
      when(() => client.updateDescription(categoryId: any(named: 'categoryId'), body: any(named: 'body')))
          .thenAnswer((_) async {});
      when(() => client.updateTemplate(categoryId: any(named: 'categoryId'), body: any(named: 'body')))
          .thenAnswer((_) async {});
      await repo.updateDescription(categoryId: 'c1', body: 'desc');
      await repo.updateTemplate(categoryId: 'c1', body: 'tpl');
      verify(() => client.updateDescription(categoryId: 'c1', body: 'desc')).called(1);
      verify(() => client.updateTemplate(categoryId: 'c1', body: 'tpl')).called(1);
    });
  });

  group('Lock-based serialization', () {
    test('concurrent createProfile calls are serialized through the Lock', () async {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());

      var inFlight = 0;
      var maxInFlight = 0;
      final completers = <Completer<Profile>>[];

      when(() => client.createProfile(any())).thenAnswer((invocation) async {
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        final completer = Completer<Profile>();
        completers.add(completer);
        // Simulate async work that the lock must serialize.
        scheduleMicrotask(() {
          completer.complete(sampleProfile(name: invocation.positionalArguments.first as String));
        });
        final p = await completer.future;
        inFlight--;
        return p;
      });

      final futures = [
        repo.createProfile('A'),
        repo.createProfile('B'),
        repo.createProfile('C'),
      ];
      await Future.wait(futures);

      expect(maxInFlight, 1, reason: 'Lock should prevent overlapping mutations');
      verify(() => client.createProfile(any())).called(3);
    });

    test('exception in mutation does not leave the lock held', () async {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());
      when(() => client.createProfile('bad')).thenThrow(DriveException('boom'));
      when(() => client.createProfile('ok')).thenAnswer((_) async => sampleProfile(name: 'ok'));

      await expectLater(repo.createProfile('bad'), throwsA(isA<DriveException>()));
      // Subsequent calls still succeed (lock released).
      final p = await repo.createProfile('ok');
      expect(p.name, 'ok');
    });
  });

  group('watch', () {
    test('watch yields stream from client.watchProfileIndex after bootstrap', () async {
      when(() => client.ensureRoot()).thenAnswer((_) async => bootstrapResult());
      when(() => client.watchProfileIndex(pollInterval: any(named: 'pollInterval')))
          .thenAnswer((_) => Stream<ProfileIndex>.value(emptyIndex()));
      when(() => client.watchProfileIndex())
          .thenAnswer((_) => Stream<ProfileIndex>.value(emptyIndex()));
      final first = await repo.watch().first;
      expect(first.profiles, isEmpty);
    });
  });
}
