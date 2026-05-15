import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

const _allowedHosts = {'www.googleapis.com', 'oauth2.googleapis.com', 'accounts.google.com'};
const _rootFolderName = 'EmailAutomation';
const _profilesFolder = 'profiles';
const _metadataFolder = 'metadata';
const _resumesFolder = 'resumes';
const _profilesIndexFile = 'profiles_index.json';
const _descriptionFile = 'description.md';
const _templateFile = 'email_template.md';
const _folderMime = 'application/vnd.google-apps.folder';
const _maxIndexWriteAttempts = 3;

class DriveException implements Exception {
  DriveException(this.message);
  final String message;
  @override
  String toString() => 'DriveException: $message';
}

class ConcurrentModificationException implements Exception {
  ConcurrentModificationException(this.message);
  final String message;
  @override
  String toString() => 'ConcurrentModificationException: $message';
}

class PreconditionFailedException implements Exception {
  PreconditionFailedException(this.fileId);
  final String fileId;
  @override
  String toString() => 'PreconditionFailedException: $fileId';
}

class BootstrappedDrive {
  BootstrappedDrive({
    required this.rootFolderId,
    required this.profilesIndex,
    required this.profilesIndexFileId,
    required this.profilesIndexEtag,
    required this.profilesFolderId,
  });
  final String rootFolderId;
  final ProfileIndex profilesIndex;
  final String profilesIndexFileId;
  final String? profilesIndexEtag;
  final String profilesFolderId;
}

class IndexWithEtag {
  IndexWithEtag({required this.index, required this.etag});
  final ProfileIndex index;
  final String? etag;
}

class JsonWithEtag {
  JsonWithEtag({required this.value, required this.etag, required this.fileId});
  final Map<String, dynamic> value;
  final String? etag;
  final String fileId;
}

typedef IndexMutator = ProfileIndex Function(ProfileIndex current);

class DriveClient {
  DriveClient({required this.auth, http.Client? httpClient, Uuid? uuid})
      : _http = httpClient ?? http.Client(),
        _uuid = uuid ?? const Uuid();

  final AuthRepository auth;
  final http.Client _http;
  final Uuid _uuid;

  IndexWithEtag? _cachedIndex;
  String? _profilesIndexFileId;
  String? _rootFolderId;
  String? _profilesFolderId;
  String? _metadataFolderId;
  Timer? _pollTimer;
  final _watchController = StreamController<ProfileIndex>.broadcast();

  IndexWithEtag? get cachedIndex => _cachedIndex;
  String? get profilesIndexFileId => _profilesIndexFileId;
  String? get rootFolderId => _rootFolderId;
  String? get profilesFolderId => _profilesFolderId;
  String? get metadataFolderId => _metadataFolderId;

  Future<Map<String, String>> _headers({Map<String, String>? extra}) async {
    final token = await auth.currentAccessToken();
    if (token == null) throw DriveException('not authenticated');
    final h = <String, String>{'Authorization': 'Bearer $token', 'Accept': 'application/json'};
    if (extra != null) h.addAll(extra);
    return h;
  }

  void _assertHost(Uri uri) {
    if (!_allowedHosts.contains(uri.host)) {
      throw DriveException('blocked outbound to ${uri.host}');
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() fn, {int attempt = 0}) async {
    final res = await fn();
    if (res.statusCode >= 500 && res.statusCode < 600 && attempt < 3) {
      await Future<void>.delayed(Duration(milliseconds: 500 * (1 << attempt)));
      return _send(fn, attempt: attempt + 1);
    }
    return res;
  }

  Future<Map<String, dynamic>?> _findFile(String name, {String? parentId, String? mimeType}) async {
    final escaped = name.replaceAll("'", r"\'");
    final filters = <String>["name='$escaped'", 'trashed=false'];
    if (mimeType != null) filters.add("mimeType='$mimeType'");
    if (parentId != null) filters.add("'$parentId' in parents");
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files').replace(queryParameters: {
      'q': filters.join(' and '),
      'fields': 'files(id,name,mimeType,parents)',
      'spaces': 'drive',
      'pageSize': '10',
    });
    _assertHost(uri);
    final res = await _send(() async => _http.get(uri, headers: await _headers()));
    if (res.statusCode != 200) throw DriveException('list failed ${res.statusCode}');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final files = (data['files'] as List).cast<Map<String, dynamic>>();
    return files.isEmpty ? null : files.first;
  }

  Future<String> _createFolder(String name, {String? parentId}) async {
    final body = <String, dynamic>{'name': name, 'mimeType': _folderMime};
    if (parentId != null) body['parents'] = [parentId];
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files')
        .replace(queryParameters: {'fields': 'id,name,mimeType,parents'});
    _assertHost(uri);
    final res = await _send(() async => _http.post(uri,
        headers: await _headers(extra: {'Content-Type': 'application/json'}),
        body: jsonEncode(body)));
    if (res.statusCode >= 300) throw DriveException('createFolder ${res.statusCode}: ${res.body}');
    return (jsonDecode(res.body) as Map<String, dynamic>)['id'] as String;
  }

  Future<String> _ensureFolder(String name, {String? parentId}) async {
    final existing = await _findFile(name, parentId: parentId, mimeType: _folderMime);
    if (existing != null) return existing['id'] as String;
    return _createFolder(name, parentId: parentId);
  }

  Future<String> _uploadJson(String name, String parentId, Map<String, dynamic> value) async {
    final boundary = 'eab${DateTime.now().microsecondsSinceEpoch}';
    final metadata = jsonEncode({'name': name, 'parents': [parentId], 'mimeType': 'application/json'});
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadata\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'
        '${jsonEncode(value)}\r\n'
        '--$boundary--';
    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files')
        .replace(queryParameters: {'uploadType': 'multipart', 'fields': 'id'});
    _assertHost(uri);
    final res = await _send(() async => _http.post(uri,
        headers: await _headers(extra: {'Content-Type': 'multipart/related; boundary=$boundary'}),
        body: body));
    if (res.statusCode >= 300) throw DriveException('uploadJson ${res.statusCode}: ${res.body}');
    return (jsonDecode(res.body) as Map<String, dynamic>)['id'] as String;
  }

  Future<IndexWithEtag> _readIndex(String fileId) async {
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId').replace(queryParameters: {'alt': 'media'});
    _assertHost(uri);
    final res = await _send(() async => _http.get(uri, headers: await _headers()));
    if (res.statusCode >= 300) throw DriveException('readJson ${res.statusCode}');
    final raw = jsonDecode(res.body) as Map<String, dynamic>;
    final etag = res.headers['etag'];
    return IndexWithEtag(index: ProfileIndex.fromJson(raw), etag: etag);
  }

  Future<BootstrappedDrive> ensureRoot() async {
    final rootFolderId = await _ensureFolder(_rootFolderName);
    final metadataFolderId = await _ensureFolder(_metadataFolder, parentId: rootFolderId);
    final profilesFolderId = await _ensureFolder(_profilesFolder, parentId: rootFolderId);

    final indexFile = await _findFile(_profilesIndexFile, parentId: metadataFolderId);
    String indexFileId;
    if (indexFile == null) {
      final seed = ProfileIndex(
        schemaVersion: 1,
        rootFolderId: rootFolderId,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        updatedBy: 'flutter-app',
        profiles: const [],
      );
      indexFileId = await _uploadJson(_profilesIndexFile, metadataFolderId, seed.toJson());
    } else {
      indexFileId = indexFile['id'] as String;
    }
    final read = await _readIndex(indexFileId);

    _rootFolderId = rootFolderId;
    _profilesFolderId = profilesFolderId;
    _metadataFolderId = metadataFolderId;
    _profilesIndexFileId = indexFileId;
    _cachedIndex = read;

    return BootstrappedDrive(
      rootFolderId: rootFolderId,
      profilesIndex: read.index,
      profilesIndexFileId: indexFileId,
      profilesIndexEtag: read.etag,
      profilesFolderId: profilesFolderId,
    );
  }

  Future<IndexWithEtag> readProfileIndex() async {
    final id = _profilesIndexFileId;
    if (id == null) throw DriveException('drive not bootstrapped');
    final fresh = await _readIndex(id);
    _cachedIndex = fresh;
    _watchController.add(fresh.index);
    return fresh;
  }

  Future<IndexWithEtag> _writeIndexWithRetry(IndexMutator mutate) async {
    final id = _profilesIndexFileId;
    if (id == null) throw DriveException('drive not bootstrapped');
    var current = _cachedIndex ?? await _readIndex(id);
    var lastError = '';
    for (var attempt = 0; attempt < _maxIndexWriteAttempts; attempt++) {
      final updated = mutate(current.index);
      final next = ProfileIndex(
        schemaVersion: updated.schemaVersion,
        rootFolderId: updated.rootFolderId,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        updatedBy: 'flutter-app',
        profiles: updated.profiles,
      );
      final res = await _patchJsonContents(id, next.toJson(), ifMatch: current.etag);
      if (res.statusCode == 412) {
        lastError = '412 precondition failed';
        if (attempt < _maxIndexWriteAttempts - 1) {
          current = await _readIndex(id);
        }
        continue;
      }
      if (res.statusCode >= 300) {
        throw DriveException('writeIndex ${res.statusCode}: ${res.body}');
      }
      final newEtag = res.headers['etag'];
      final result = IndexWithEtag(index: next, etag: newEtag);
      _cachedIndex = result;
      _watchController.add(next);
      return result;
    }
    throw ConcurrentModificationException('profiles_index.json: $lastError after $_maxIndexWriteAttempts attempts');
  }

  Future<http.Response> _patchJsonContents(String fileId, Map<String, dynamic> value, {String? ifMatch}) async {
    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files/$fileId')
        .replace(queryParameters: {'uploadType': 'media', 'fields': 'id'});
    _assertHost(uri);
    final headers = await _headers(extra: {
      'Content-Type': 'application/json',
      if (ifMatch != null) 'If-Match': ifMatch,
    });
    final body = jsonEncode(value);
    return _send(() async => _http.patch(uri, headers: headers, body: body));
  }

  Future<String> _uploadBytes(
    String name,
    String parentId,
    Uint8List bytes,
    String mimeType,
  ) async {
    final boundary = 'eabb${DateTime.now().microsecondsSinceEpoch}';
    final metadata = jsonEncode({'name': name, 'parents': [parentId], 'mimeType': mimeType});
    final headerPart = utf8.encode(
      '--$boundary\r\n'
      'Content-Type: application/json; charset=UTF-8\r\n\r\n'
      '$metadata\r\n'
      '--$boundary\r\n'
      'Content-Type: $mimeType\r\n\r\n',
    );
    final closing = utf8.encode('\r\n--$boundary--');
    final body = Uint8List(headerPart.length + bytes.length + closing.length)
      ..setRange(0, headerPart.length, headerPart)
      ..setRange(headerPart.length, headerPart.length + bytes.length, bytes)
      ..setRange(headerPart.length + bytes.length, headerPart.length + bytes.length + closing.length, closing);
    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files')
        .replace(queryParameters: {'uploadType': 'multipart', 'fields': 'id'});
    _assertHost(uri);
    final res = await _send(() async => _http.post(uri,
        headers: await _headers(extra: {'Content-Type': 'multipart/related; boundary=$boundary'}),
        body: body));
    if (res.statusCode >= 300) throw DriveException('uploadBytes ${res.statusCode}: ${res.body}');
    return (jsonDecode(res.body) as Map<String, dynamic>)['id'] as String;
  }

  Future<String> _uploadText(String name, String parentId, String text) async {
    return _uploadBytes(name, parentId, Uint8List.fromList(utf8.encode(text)), 'text/markdown');
  }

  Future<void> _patchTextContents(String fileId, String text) async {
    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files/$fileId')
        .replace(queryParameters: {'uploadType': 'media', 'fields': 'id'});
    _assertHost(uri);
    final res = await _send(() async => _http.patch(uri,
        headers: await _headers(extra: {'Content-Type': 'text/markdown'}),
        body: text));
    if (res.statusCode >= 300) throw DriveException('patchText ${res.statusCode}: ${res.body}');
  }

  Future<void> _deleteFile(String fileId) async {
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId');
    _assertHost(uri);
    final res = await _send(() async => _http.delete(uri, headers: await _headers()));
    if (res.statusCode >= 300 && res.statusCode != 404) {
      throw DriveException('deleteFile ${res.statusCode}: ${res.body}');
    }
  }

  Profile _findProfile(ProfileIndex idx, String profileId) {
    for (final p in idx.profiles) {
      if (p.id == profileId) return p;
    }
    throw DriveException('profile not found: $profileId');
  }

  Category _findCategory(ProfileIndex idx, String categoryId) {
    for (final p in idx.profiles) {
      for (final c in p.categories) {
        if (c.id == categoryId) return c;
      }
    }
    throw DriveException('category not found: $categoryId');
  }

  Profile _profileForCategory(ProfileIndex idx, String categoryId) {
    for (final p in idx.profiles) {
      for (final c in p.categories) {
        if (c.id == categoryId) return p;
      }
    }
    throw DriveException('parent profile not found for category: $categoryId');
  }

  Future<Profile> createProfile(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw DriveException('profile name required');
    final parentId = _profilesFolderId;
    if (parentId == null) throw DriveException('drive not bootstrapped');
    final folderId = await _createFolder(trimmed, parentId: parentId);
    final profile = Profile(
      id: _uuid.v4(),
      name: trimmed,
      fileId: folderId,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      categories: const [],
    );
    await _writeIndexWithRetry((idx) => ProfileIndex(
          schemaVersion: idx.schemaVersion,
          rootFolderId: idx.rootFolderId,
          updatedAt: idx.updatedAt,
          updatedBy: idx.updatedBy,
          profiles: [...idx.profiles, profile],
        ));
    return profile;
  }

  Future<Category> createCategory({required String profileId, required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw DriveException('category name required');
    final cached = _cachedIndex?.index ?? (await readProfileIndex()).index;
    final parent = _findProfile(cached, profileId);
    final folderId = await _createFolder(trimmed, parentId: parent.fileId);
    await _ensureFolder(_resumesFolder, parentId: folderId);
    final descId = await _uploadText(_descriptionFile, folderId, '');
    final tplId = await _uploadText(_templateFile, folderId, '');
    final category = Category(
      id: _uuid.v4(),
      name: trimmed,
      fileId: folderId,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      resumes: const [],
      descriptionFileId: descId,
      templateFileId: tplId,
    );
    await _writeIndexWithRetry((idx) => ProfileIndex(
          schemaVersion: idx.schemaVersion,
          rootFolderId: idx.rootFolderId,
          updatedAt: idx.updatedAt,
          updatedBy: idx.updatedBy,
          profiles: [
            for (final p in idx.profiles)
              if (p.id == profileId)
                Profile(
                  id: p.id,
                  name: p.name,
                  fileId: p.fileId,
                  createdAt: p.createdAt,
                  icon: p.icon,
                  categories: [...p.categories, category],
                )
              else
                p,
          ],
        ));
    return category;
  }

  Future<Resume> uploadResume({
    required String categoryId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final cached = _cachedIndex?.index ?? (await readProfileIndex()).index;
    final category = _findCategory(cached, categoryId);
    final resumesFolderId = await _ensureFolder(_resumesFolder, parentId: category.fileId);
    final fileId = await _uploadBytes(filename, resumesFolderId, bytes, mimeType);
    final resume = Resume(
      id: _uuid.v4(),
      name: filename,
      fileId: fileId,
      uploadedAt: DateTime.now().toUtc().toIso8601String(),
      sizeBytes: bytes.length,
      mimeType: mimeType,
    );
    await _mutateCategory(categoryId, (c) => Category(
          id: c.id,
          name: c.name,
          fileId: c.fileId,
          createdAt: c.createdAt,
          defaultResumeId: c.defaultResumeId ?? resume.id,
          descriptionFileId: c.descriptionFileId,
          templateFileId: c.templateFileId,
          resumes: [...c.resumes, resume],
        ));
    return resume;
  }

  Future<void> deleteResume({required String categoryId, required String resumeId}) async {
    final cached = _cachedIndex?.index ?? (await readProfileIndex()).index;
    final category = _findCategory(cached, categoryId);
    final resume = category.resumes.firstWhere(
      (r) => r.id == resumeId,
      orElse: () => throw DriveException('resume not found: $resumeId'),
    );
    await _deleteFile(resume.fileId);
    await _mutateCategory(categoryId, (c) {
      final remaining = [for (final r in c.resumes) if (r.id != resumeId) r];
      var newDefault = c.defaultResumeId;
      if (newDefault == resumeId) {
        newDefault = remaining.isEmpty ? null : remaining.first.id;
      }
      return Category(
        id: c.id,
        name: c.name,
        fileId: c.fileId,
        createdAt: c.createdAt,
        defaultResumeId: newDefault,
        descriptionFileId: c.descriptionFileId,
        templateFileId: c.templateFileId,
        resumes: remaining,
      );
    });
  }

  Future<void> setDefaultResume({required String categoryId, required String resumeId}) async {
    final cached = _cachedIndex?.index ?? (await readProfileIndex()).index;
    final category = _findCategory(cached, categoryId);
    final exists = category.resumes.any((r) => r.id == resumeId);
    if (!exists) throw DriveException('resume not in category: $resumeId');
    await _mutateCategory(categoryId, (c) => Category(
          id: c.id,
          name: c.name,
          fileId: c.fileId,
          createdAt: c.createdAt,
          defaultResumeId: resumeId,
          descriptionFileId: c.descriptionFileId,
          templateFileId: c.templateFileId,
          resumes: c.resumes,
        ));
  }

  Future<void> updateDescription({required String categoryId, required String body}) async {
    await _updateMarkdown(
      categoryId: categoryId,
      body: body,
      filename: _descriptionFile,
      pickFileId: (c) => c.descriptionFileId,
      assignFileId: (c, id) => Category(
        id: c.id,
        name: c.name,
        fileId: c.fileId,
        createdAt: c.createdAt,
        defaultResumeId: c.defaultResumeId,
        descriptionFileId: id,
        templateFileId: c.templateFileId,
        resumes: c.resumes,
      ),
    );
  }

  Future<void> updateTemplate({required String categoryId, required String body}) async {
    await _updateMarkdown(
      categoryId: categoryId,
      body: body,
      filename: _templateFile,
      pickFileId: (c) => c.templateFileId,
      assignFileId: (c, id) => Category(
        id: c.id,
        name: c.name,
        fileId: c.fileId,
        createdAt: c.createdAt,
        defaultResumeId: c.defaultResumeId,
        descriptionFileId: c.descriptionFileId,
        templateFileId: id,
        resumes: c.resumes,
      ),
    );
  }

  Future<void> _updateMarkdown({
    required String categoryId,
    required String body,
    required String filename,
    required String? Function(Category c) pickFileId,
    required Category Function(Category c, String id) assignFileId,
  }) async {
    final cached = _cachedIndex?.index ?? (await readProfileIndex()).index;
    final category = _findCategory(cached, categoryId);
    final existingId = pickFileId(category);
    if (existingId != null) {
      await _patchTextContents(existingId, body);
      return;
    }
    final newId = await _uploadText(filename, category.fileId, body);
    await _mutateCategory(categoryId, (c) => assignFileId(c, newId));
  }

  Future<void> _mutateCategory(String categoryId, Category Function(Category c) mutate) async {
    await _writeIndexWithRetry((idx) {
      final parent = _profileForCategory(idx, categoryId);
      return ProfileIndex(
        schemaVersion: idx.schemaVersion,
        rootFolderId: idx.rootFolderId,
        updatedAt: idx.updatedAt,
        updatedBy: idx.updatedBy,
        profiles: [
          for (final p in idx.profiles)
            if (p.id == parent.id)
              Profile(
                id: p.id,
                name: p.name,
                fileId: p.fileId,
                createdAt: p.createdAt,
                icon: p.icon,
                categories: [
                  for (final c in p.categories)
                    if (c.id == categoryId) mutate(c) else c,
                ],
              )
            else
              p,
        ],
      );
    });
  }

  Future<Uint8List> downloadFileBytes(String fileId) async {
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId')
        .replace(queryParameters: {'alt': 'media'});
    _assertHost(uri);
    final res = await _send(() async => _http.get(uri, headers: await _headers()));
    if (res.statusCode >= 300) {
      throw DriveException('downloadFileBytes ${res.statusCode}');
    }
    return res.bodyBytes;
  }

  Future<String?> findMetadataFile(String name) async {
    final parent = _metadataFolderId;
    if (parent == null) throw DriveException('drive not bootstrapped');
    final hit = await _findFile(name, parentId: parent);
    return hit?['id'] as String?;
  }

  Future<JsonWithEtag> readMetadataJson(String fileId) async {
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId')
        .replace(queryParameters: {'alt': 'media'});
    _assertHost(uri);
    final res = await _send(() async => _http.get(uri, headers: await _headers()));
    if (res.statusCode >= 300) {
      throw DriveException('readMetadataJson ${res.statusCode}');
    }
    final raw = jsonDecode(res.body) as Map<String, dynamic>;
    return JsonWithEtag(value: raw, etag: res.headers['etag'], fileId: fileId);
  }

  Future<String> createMetadataJson(String name, Map<String, dynamic> value) async {
    final parent = _metadataFolderId;
    if (parent == null) throw DriveException('drive not bootstrapped');
    return _uploadJson(name, parent, value);
  }

  Future<JsonWithEtag> patchMetadataJson(
    String fileId,
    Map<String, dynamic> value, {
    String? ifMatch,
  }) async {
    final res = await _patchJsonContents(fileId, value, ifMatch: ifMatch);
    if (res.statusCode == 412) {
      throw PreconditionFailedException(fileId);
    }
    if (res.statusCode >= 300) {
      throw DriveException('patchMetadataJson ${res.statusCode}: ${res.body}');
    }
    return JsonWithEtag(value: value, etag: res.headers['etag'], fileId: fileId);
  }

  Stream<ProfileIndex> watchProfileIndex({Duration pollInterval = const Duration(seconds: 60)}) {
    final controller = StreamController<ProfileIndex>();
    StreamSubscription<ProfileIndex>? sub;
    Timer? timer;

    void start() {
      final cached = _cachedIndex;
      if (cached != null) controller.add(cached.index);
      sub = _watchController.stream.listen(controller.add);
      timer = Timer.periodic(pollInterval, (_) async {
        try {
          await readProfileIndex();
        } on Object catch (_) {
          // Swallow poll errors so the stream keeps emitting on the next tick.
        }
      });
    }

    controller
      ..onListen = start
      ..onCancel = () async {
        timer?.cancel();
        await sub?.cancel();
      };
    return controller.stream;
  }

  void dispose() {
    _pollTimer?.cancel();
    _watchController.close();
    _http.close();
  }
}
