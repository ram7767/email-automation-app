import 'dart:typed_data';

import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfilesNotifier extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<Profile> createProfile(String name) async {
    state = const AsyncValue.loading();
    final repo = ref.read(profilesRepositoryProvider);
    try {
      final p = await repo.createProfile(name);
      state = const AsyncValue.data(null);
      ref.invalidate(profileIndexStreamProvider);
      return p;
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<Category> createCategory({required String profileId, required String name}) async {
    state = const AsyncValue.loading();
    final repo = ref.read(profilesRepositoryProvider);
    try {
      final c = await repo.createCategory(profileId: profileId, name: name);
      state = const AsyncValue.data(null);
      ref.invalidate(profileIndexStreamProvider);
      return c;
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<Resume> uploadResume({
    required String categoryId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    state = const AsyncValue.loading();
    final repo = ref.read(profilesRepositoryProvider);
    try {
      final r = await repo.uploadResume(
        categoryId: categoryId,
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );
      state = const AsyncValue.data(null);
      ref.invalidate(profileIndexStreamProvider);
      return r;
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> deleteResume({required String categoryId, required String resumeId}) async {
    state = const AsyncValue.loading();
    final repo = ref.read(profilesRepositoryProvider);
    try {
      await repo.deleteResume(categoryId: categoryId, resumeId: resumeId);
      state = const AsyncValue.data(null);
      ref.invalidate(profileIndexStreamProvider);
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> setDefaultResume({required String categoryId, required String resumeId}) async {
    state = const AsyncValue.loading();
    final repo = ref.read(profilesRepositoryProvider);
    try {
      await repo.setDefaultResume(categoryId: categoryId, resumeId: resumeId);
      state = const AsyncValue.data(null);
      ref.invalidate(profileIndexStreamProvider);
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> updateDescription({required String categoryId, required String body}) async {
    final repo = ref.read(profilesRepositoryProvider);
    try {
      await repo.updateDescription(categoryId: categoryId, body: body);
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> updateTemplate({required String categoryId, required String body}) async {
    final repo = ref.read(profilesRepositoryProvider);
    try {
      await repo.updateTemplate(categoryId: categoryId, body: body);
    } on Object catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final profilesNotifierProvider =
    AsyncNotifierProvider<ProfilesNotifier, void>(ProfilesNotifier.new);
