import 'dart:async';
import 'dart:typed_data';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:synchronized/synchronized.dart';

class ProfilesRepository {
  ProfilesRepository(this._client);

  final DriveClient _client;
  final Lock _lock = Lock();
  ProfileIndex? _cache;
  bool _bootstrapped = false;

  ProfileIndex? get cached => _cache;

  Future<ProfileIndex> ensureBootstrap() async {
    if (_bootstrapped) {
      final c = _cache;
      if (c != null) return c;
    }
    final boot = await _client.ensureRoot();
    _cache = boot.profilesIndex;
    _bootstrapped = true;
    return boot.profilesIndex;
  }

  Future<ProfileIndex> read({bool force = false}) async {
    await ensureBootstrap();
    if (!force) {
      final c = _cache;
      if (c != null) return c;
    }
    final read = await _client.readProfileIndex();
    _cache = read.index;
    return read.index;
  }

  Stream<ProfileIndex> watch() async* {
    await ensureBootstrap();
    yield* _client.watchProfileIndex();
  }

  List<Category> categoriesByProfile(String profileId) {
    final c = _cache;
    if (c == null) return const [];
    for (final p in c.profiles) {
      if (p.id == profileId) return p.categories;
    }
    return const [];
  }

  Future<Profile> createProfile(String name) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      final profile = await _client.createProfile(name);
      _cache = _client.cachedIndex?.index ?? _cache;
      return profile;
    });
  }

  Future<Category> createCategory({required String profileId, required String name}) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      final cat = await _client.createCategory(profileId: profileId, name: name);
      _cache = _client.cachedIndex?.index ?? _cache;
      return cat;
    });
  }

  Future<Resume> uploadResume({
    required String categoryId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      final r = await _client.uploadResume(
        categoryId: categoryId,
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );
      _cache = _client.cachedIndex?.index ?? _cache;
      return r;
    });
  }

  Future<void> deleteResume({required String categoryId, required String resumeId}) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      await _client.deleteResume(categoryId: categoryId, resumeId: resumeId);
      _cache = _client.cachedIndex?.index ?? _cache;
    });
  }

  Future<void> setDefaultResume({required String categoryId, required String resumeId}) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      await _client.setDefaultResume(categoryId: categoryId, resumeId: resumeId);
      _cache = _client.cachedIndex?.index ?? _cache;
    });
  }

  Future<void> updateDescription({required String categoryId, required String body}) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      await _client.updateDescription(categoryId: categoryId, body: body);
      _cache = _client.cachedIndex?.index ?? _cache;
    });
  }

  Future<void> updateTemplate({required String categoryId, required String body}) {
    return _lock.synchronized(() async {
      await ensureBootstrap();
      await _client.updateTemplate(categoryId: categoryId, body: body);
      _cache = _client.cachedIndex?.index ?? _cache;
    });
  }
}
