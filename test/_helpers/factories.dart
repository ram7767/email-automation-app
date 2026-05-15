import 'package:email_automation/core/drive/profile_index.dart';

ProfileIndex emptyIndex({String rootFolderId = 'root_id'}) => ProfileIndex(
      schemaVersion: 1,
      rootFolderId: rootFolderId,
      updatedAt: '2026-05-15T00:00:00.000Z',
      updatedBy: 'flutter-app',
      profiles: const [],
    );

Profile sampleProfile({
  String id = 'p1',
  String name = 'Flutter',
  String fileId = 'pf_1',
  List<Category> categories = const [],
}) =>
    Profile(
      id: id,
      name: name,
      fileId: fileId,
      createdAt: '2026-05-15T00:00:00.000Z',
      categories: categories,
    );

Category sampleCategory({
  String id = 'c1',
  String name = 'Senior Engineer',
  String fileId = 'cf_1',
  String? defaultResumeId,
  String? descriptionFileId,
  String? templateFileId,
  List<Resume> resumes = const [],
}) =>
    Category(
      id: id,
      name: name,
      fileId: fileId,
      createdAt: '2026-05-15T00:00:00.000Z',
      defaultResumeId: defaultResumeId,
      descriptionFileId: descriptionFileId,
      templateFileId: templateFileId,
      resumes: resumes,
    );

Resume sampleResume({
  String id = 'r1',
  String name = 'resume.pdf',
  String fileId = 'rf_1',
  int sizeBytes = 1024,
  String mimeType = 'application/pdf',
}) =>
    Resume(
      id: id,
      name: name,
      fileId: fileId,
      uploadedAt: '2026-05-15T00:00:00.000Z',
      sizeBytes: sizeBytes,
      mimeType: mimeType,
    );

ProfileIndex indexWith(List<Profile> profiles) => ProfileIndex(
      schemaVersion: 1,
      rootFolderId: 'root_id',
      updatedAt: '2026-05-15T00:00:00.000Z',
      updatedBy: 'flutter-app',
      profiles: profiles,
    );
