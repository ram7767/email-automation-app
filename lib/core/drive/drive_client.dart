import 'dart:convert';

import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:http/http.dart' as http;

const _allowedHosts = {'www.googleapis.com', 'oauth2.googleapis.com', 'accounts.google.com'};
const _rootFolderName = 'EmailAutomation';
const _metadataFolder = 'metadata';
const _profilesIndexFile = 'profiles_index.json';
const _folderMime = 'application/vnd.google-apps.folder';

class DriveException implements Exception {
  DriveException(this.message);
  final String message;
  @override
  String toString() => 'DriveException: $message';
}

class BootstrappedDrive {
  BootstrappedDrive({required this.rootFolderId, required this.profilesIndex, required this.profilesIndexFileId});
  final String rootFolderId;
  final ProfileIndex profilesIndex;
  final String profilesIndexFileId;
}

class DriveClient {
  DriveClient({required this.auth, http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final AuthRepository auth;
  final http.Client _http;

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

  Future<Map<String, dynamic>> _readJson(String fileId) async {
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId').replace(queryParameters: {'alt': 'media'});
    _assertHost(uri);
    final res = await _send(() async => _http.get(uri, headers: await _headers()));
    if (res.statusCode >= 300) throw DriveException('readJson ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<BootstrappedDrive> ensureRoot() async {
    final rootFolderId = await _ensureFolder(_rootFolderName);
    final metadataFolderId = await _ensureFolder(_metadataFolder, parentId: rootFolderId);
    await _ensureFolder('profiles', parentId: rootFolderId);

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
    final raw = await _readJson(indexFileId);
    return BootstrappedDrive(
      rootFolderId: rootFolderId,
      profilesIndex: ProfileIndex.fromJson(raw),
      profilesIndexFileId: indexFileId,
    );
  }
}
