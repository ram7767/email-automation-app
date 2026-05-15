import 'dart:convert';
import 'dart:typed_data';

import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/token_store.dart';
import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

class _MemoryTokenStore implements TokenStore {
  String? _a;
  String? _i;
  @override
  Future<String?> readAccessToken() async => _a ?? 'access';
  @override
  Future<String?> readIdToken() async => _i;
  @override
  Future<void> writeAccessToken(String token) async => _a = token;
  @override
  Future<void> writeIdToken(String token) async => _i = token;
  @override
  Future<void> clear() async {
    _a = null;
    _i = null;
  }
}

class _StubAuth extends AuthRepository {
  _StubAuth()
      : super(
          googleSignIn: GoogleSignIn(scopes: const []),
          tokenStore: _MemoryTokenStore(),
        );
}

typedef _Handler = Future<http.Response> Function(http.Request request);

class _FakeHttp extends http.BaseClient {
  _FakeHttp(this._handlers);

  final List<_Handler> _handlers;
  final List<http.Request> calls = [];
  int _idx = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final captured = http.Request(request.method, request.url)
      ..headers.addAll(request.headers);
    if (request is http.Request) captured.body = request.body;
    calls.add(captured);
    if (_idx >= _handlers.length) {
      throw StateError('unexpected request #${_idx + 1}: ${request.method} ${request.url}');
    }
    final handler = _handlers[_idx++];
    final res = await handler(captured);
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([utf8.encode(res.body)]),
      res.statusCode,
      headers: res.headers,
      request: request,
    );
  }
}

http.Response _json(Map<String, dynamic> body, {int status = 200, Map<String, String> headers = const {}}) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json', ...headers});

void main() {
  late _StubAuth auth;

  setUp(() => auth = _StubAuth());
  tearDown(() => auth.dispose());

  group('DriveClient.ensureRoot', () {
    test('creates folders and seeds profiles_index when none exist', () async {
      final responses = <_Handler>[
        // findFile EmailAutomation -> empty
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        // create root
        (_) async => _json({'id': 'root_id'}),
        // findFile metadata
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        // create metadata
        (_) async => _json({'id': 'meta_id'}),
        // findFile profiles
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        // create profiles
        (_) async => _json({'id': 'profiles_id'}),
        // findFile profiles_index.json
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        // upload index
        (_) async => _json({'id': 'idx_id'}),
        // read index
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'updatedBy': 'flutter-app',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);

      final boot = await c.ensureRoot();
      expect(boot.rootFolderId, 'root_id');
      expect(boot.profilesFolderId, 'profiles_id');
      expect(boot.profilesIndexFileId, 'idx_id');
      expect(boot.profilesIndex.profiles, isEmpty);
      expect(boot.profilesIndexEtag, 'W/"1"');
    });

    test('reuses existing folders and index file', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"7"'}),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      final boot = await c.ensureRoot();
      expect(boot.profilesIndexFileId, 'idx_id');
      expect(boot.profilesIndexEtag, 'W/"7"');
    });
  });

  group('DriveClient.createProfile', () {
    test('creates folder, appends profile via PATCH with If-Match', () async {
      final responses = <_Handler>[
        // ensureRoot - root not there
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'root_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'meta_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'profiles_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'idx_id'}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
        // createProfile: createFolder
        (_) async => _json({'id': 'pf_id'}),
        // patch index
        (req) async {
          expect(req.headers['If-Match'], 'W/"1"');
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect((body['profiles'] as List).length, 1);
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake, uuid: const Uuid());
      await c.ensureRoot();
      final p = await c.createProfile('Flutter');
      expect(p.name, 'Flutter');
      expect(p.fileId, 'pf_id');
      expect(c.cachedIndex?.etag, 'W/"2"');
    });

    test('rejects empty name', () async {
      final fake = _FakeHttp(const []);
      final c = DriveClient(auth: auth, httpClient: fake);
      // no bootstrap needed because we throw on empty
      await c.ensureRoot().catchError((_) async {
        // unreachable; we expect createProfile validation to throw before drive calls
        return BootstrappedDrive(
          rootFolderId: 'r',
          profilesIndex: ProfileIndex(
              schemaVersion: 1,
              rootFolderId: 'r',
              updatedAt: '',
              profiles: const []),
          profilesIndexFileId: 'i',
          profilesIndexEtag: null,
          profilesFolderId: 'p',
        );
      });
      expect(() => c.createProfile('   '), throwsA(isA<DriveException>()));
    });
  });

  group('ETag merge-on-412', () {
    test('writeIndexWithRetry retries on 412 then succeeds', () async {
      final responses = <_Handler>[
        // bootstrap
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
        // createProfile: createFolder
        (_) async => _json({'id': 'pf_id'}),
        // first PATCH -> 412
        (_) async => http.Response('', 412),
        // re-read (server has new content)
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[
            {
              'id': 'other',
              'name': 'Other',
              'fileId': 'other_pf',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': <Map<String, dynamic>>[],
            }
          ],
        }, headers: {'etag': 'W/"2"'}),
        // second PATCH -> 200
        (req) async {
          expect(req.headers['If-Match'], 'W/"2"');
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect((body['profiles'] as List).length, 2);
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"3"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.createProfile('Flutter');
      expect(c.cachedIndex?.etag, 'W/"3"');
      expect(c.cachedIndex?.index.profiles.length, 2);
    });

    test('throws ConcurrentModificationException after 3 failed retries', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
        (_) async => _json({'id': 'pf_id'}),
        // 3 attempts: each PATCH -> 412 then re-read
        (_) async => http.Response('', 412),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"2"'}),
        (_) async => http.Response('', 412),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"3"'}),
        (_) async => http.Response('', 412),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await expectLater(
        c.createProfile('Flutter'),
        throwsA(isA<ConcurrentModificationException>()),
      );
    });
  });

  group('createCategory', () {
    test('creates folder + resumes folder + description + template + index entry', () async {
      final responses = <_Handler>[
        // bootstrap
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': <Map<String, dynamic>>[],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        // create category folder
        (_) async => _json({'id': 'cf_1'}),
        // ensureFolder resumes (find -> empty, create)
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'rs_1'}),
        // upload description.md
        (_) async => _json({'id': 'desc_1'}),
        // upload email_template.md
        (_) async => _json({'id': 'tpl_1'}),
        // PATCH index
        (req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final firstProfile = (body['profiles'] as List).first as Map<String, dynamic>;
          final cats = firstProfile['categories'] as List;
          expect(cats.length, 1);
          final cat = cats.first as Map<String, dynamic>;
          expect(cat['descriptionFileId'], 'desc_1');
          expect(cat['templateFileId'], 'tpl_1');
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      final cat = await c.createCategory(profileId: 'p1', name: 'Senior');
      expect(cat.fileId, 'cf_1');
      expect(cat.descriptionFileId, 'desc_1');
    });
  });

  group('uploadResume / setDefault / delete', () {
    Future<DriveClient> bootedWithCategory() async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': [
                {
                  'id': 'c1',
                  'name': 'Senior',
                  'fileId': 'cf_1',
                  'createdAt': '2026-05-15T00:00:00.000Z',
                  'resumes': <Map<String, dynamic>>[],
                }
              ],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        // ensureFolder resumes inside category (find -> existing)
        (_) async => _json({'files': [{'id': 'rs_1'}]}),
        // upload resume bytes
        (_) async => _json({'id': 'resume_file_1'}),
        // PATCH index
        (_) async => _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'}),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.uploadResume(
        categoryId: 'c1',
        bytes: Uint8List.fromList([1, 2, 3]),
        filename: 'resume.pdf',
        mimeType: 'application/pdf',
      );
      return c;
    }

    test('uploadResume sets first as default', () async {
      final c = await bootedWithCategory();
      final cat = c.cachedIndex!.index.profiles.first.categories.first;
      expect(cat.resumes.length, 1);
      expect(cat.defaultResumeId, cat.resumes.first.id);
    });

    test('setDefaultResume mutates index', () async {
      // Build a category with two resumes via direct two uploads.
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': [
                {
                  'id': 'c1',
                  'name': 'Senior',
                  'fileId': 'cf_1',
                  'createdAt': '2026-05-15T00:00:00.000Z',
                  'defaultResumeId': 'rA',
                  'resumes': [
                    {
                      'id': 'rA',
                      'name': 'a.pdf',
                      'fileId': 'fA',
                      'uploadedAt': '2026-05-15T00:00:00.000Z',
                      'sizeBytes': 1,
                    },
                    {
                      'id': 'rB',
                      'name': 'b.pdf',
                      'fileId': 'fB',
                      'uploadedAt': '2026-05-15T00:00:00.000Z',
                      'sizeBytes': 2,
                    },
                  ],
                }
              ],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        // PATCH index -> 200
        (req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final firstProfile = (body['profiles'] as List).first as Map<String, dynamic>;
          final cat = (firstProfile['categories'] as List).first as Map<String, dynamic>;
          expect(cat['defaultResumeId'], 'rB');
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.setDefaultResume(categoryId: 'c1', resumeId: 'rB');
    });

    test('deleteResume calls drive delete and removes from index', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': [
                {
                  'id': 'c1',
                  'name': 'Senior',
                  'fileId': 'cf_1',
                  'createdAt': '2026-05-15T00:00:00.000Z',
                  'defaultResumeId': 'rA',
                  'resumes': [
                    {'id': 'rA', 'name': 'a.pdf', 'fileId': 'fA', 'uploadedAt': '2026-05-15T00:00:00.000Z', 'sizeBytes': 1},
                  ],
                }
              ],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        // delete file
        (req) async {
          expect(req.method, 'DELETE');
          expect(req.url.path, '/drive/v3/files/fA');
          return http.Response('', 204);
        },
        // patch index
        (req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final firstProfile = (body['profiles'] as List).first as Map<String, dynamic>;
          final cat = (firstProfile['categories'] as List).first as Map<String, dynamic>;
          expect(cat['resumes'], isEmpty);
          expect(cat['defaultResumeId'], isNull);
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.deleteResume(categoryId: 'c1', resumeId: 'rA');
    });
  });

  group('updateDescription / updateTemplate', () {
    test('updateDescription PATCHes existing markdown file', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': [
                {
                  'id': 'c1',
                  'name': 'Senior',
                  'fileId': 'cf_1',
                  'createdAt': '2026-05-15T00:00:00.000Z',
                  'descriptionFileId': 'desc_1',
                  'resumes': <Map<String, dynamic>>[],
                }
              ],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        (req) async {
          expect(req.method, 'PATCH');
          expect(req.body, 'Hello world');
          return http.Response(jsonEncode({'id': 'desc_1'}), 200);
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.updateDescription(categoryId: 'c1', body: 'Hello world');
    });

    test('updateTemplate uploads new file when none exists, then updates index', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': [
            {
              'id': 'p1',
              'name': 'Flutter',
              'fileId': 'pf_1',
              'createdAt': '2026-05-15T00:00:00.000Z',
              'categories': [
                {
                  'id': 'c1',
                  'name': 'Senior',
                  'fileId': 'cf_1',
                  'createdAt': '2026-05-15T00:00:00.000Z',
                  'resumes': <Map<String, dynamic>>[],
                }
              ],
            }
          ],
        }, headers: {'etag': 'W/"1"'}),
        // upload template
        (_) async => _json({'id': 'tpl_new'}),
        // patch index
        (req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final firstProfile = (body['profiles'] as List).first as Map<String, dynamic>;
          final cat = (firstProfile['categories'] as List).first as Map<String, dynamic>;
          expect(cat['templateFileId'], 'tpl_new');
          return _json({'id': 'idx_id'}, headers: {'etag': 'W/"2"'});
        },
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      await c.updateTemplate(categoryId: 'c1', body: 'Subject: Hi');
    });
  });

  group('host whitelist + retry', () {
    test('readProfileIndex throws when not bootstrapped', () async {
      final c = DriveClient(auth: auth, httpClient: _FakeHttp(const []));
      expect(c.readProfileIndex(), throwsA(isA<DriveException>()));
    });

    test('5xx triggers backoff retry then succeeds', () async {
      final responses = <_Handler>[
        (_) async => http.Response('', 500),
        (_) async => http.Response('', 500),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'root_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'meta_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'profiles_id'}),
        (_) async => _json({'files': <Map<String, dynamic>>[]}),
        (_) async => _json({'id': 'idx_id'}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      final boot = await c.ensureRoot();
      expect(boot.profilesIndexFileId, 'idx_id');
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('watchProfileIndex', () {
    test('emits cached value immediately on listen', () async {
      final responses = <_Handler>[
        (_) async => _json({'files': [{'id': 'root_id'}]}),
        (_) async => _json({'files': [{'id': 'meta_id'}]}),
        (_) async => _json({'files': [{'id': 'profiles_id'}]}),
        (_) async => _json({'files': [{'id': 'idx_id'}]}),
        (_) async => _json({
          'schemaVersion': 1,
          'rootFolderId': 'root_id',
          'updatedAt': '2026-05-15T00:00:00.000Z',
          'profiles': <Map<String, dynamic>>[],
        }, headers: {'etag': 'W/"1"'}),
      ];
      final fake = _FakeHttp(responses);
      final c = DriveClient(auth: auth, httpClient: fake);
      await c.ensureRoot();
      final stream = c.watchProfileIndex(pollInterval: const Duration(hours: 1));
      final first = await stream.first;
      expect(first.profiles, isEmpty);
      c.dispose();
    });
  });
}
