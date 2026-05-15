class Resume {
  Resume({
    required this.id,
    required this.name,
    required this.fileId,
    required this.uploadedAt,
    required this.sizeBytes,
    this.mimeType,
  });

  factory Resume.fromJson(Map<String, dynamic> j) => Resume(
        id: j['id'] as String,
        name: j['name'] as String,
        fileId: j['fileId'] as String,
        uploadedAt: j['uploadedAt'] as String,
        sizeBytes: j['sizeBytes'] as int,
        mimeType: j['mimeType'] as String?,
      );

  final String id;
  final String name;
  final String fileId;
  final String uploadedAt;
  final int sizeBytes;
  final String? mimeType;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fileId': fileId,
        'uploadedAt': uploadedAt,
        'sizeBytes': sizeBytes,
        if (mimeType != null) 'mimeType': mimeType,
      };
}

class Category {
  Category({
    required this.id,
    required this.name,
    required this.fileId,
    required this.createdAt,
    required this.resumes,
    this.defaultResumeId,
    this.descriptionFileId,
    this.templateFileId,
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'] as String,
        name: j['name'] as String,
        fileId: j['fileId'] as String,
        createdAt: j['createdAt'] as String,
        defaultResumeId: j['defaultResumeId'] as String?,
        descriptionFileId: j['descriptionFileId'] as String?,
        templateFileId: j['templateFileId'] as String?,
        resumes: (j['resumes'] as List).cast<Map<String, dynamic>>().map(Resume.fromJson).toList(),
      );

  final String id;
  final String name;
  final String fileId;
  final String createdAt;
  final String? defaultResumeId;
  final String? descriptionFileId;
  final String? templateFileId;
  final List<Resume> resumes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fileId': fileId,
        'createdAt': createdAt,
        'defaultResumeId': defaultResumeId,
        'descriptionFileId': descriptionFileId,
        'templateFileId': templateFileId,
        'resumes': resumes.map((r) => r.toJson()).toList(),
      };
}

class Profile {
  Profile({
    required this.id,
    required this.name,
    required this.fileId,
    required this.createdAt,
    required this.categories,
    this.icon,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        fileId: j['fileId'] as String,
        createdAt: j['createdAt'] as String,
        icon: j['icon'] as String?,
        categories: (j['categories'] as List).cast<Map<String, dynamic>>().map(Category.fromJson).toList(),
      );

  final String id;
  final String name;
  final String fileId;
  final String createdAt;
  final String? icon;
  final List<Category> categories;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fileId': fileId,
        'createdAt': createdAt,
        if (icon != null) 'icon': icon,
        'categories': categories.map((c) => c.toJson()).toList(),
      };
}

class ProfileIndex {
  ProfileIndex({
    required this.schemaVersion,
    required this.rootFolderId,
    required this.updatedAt,
    required this.profiles,
    this.updatedBy,
  });

  factory ProfileIndex.fromJson(Map<String, dynamic> j) => ProfileIndex(
        schemaVersion: j['schemaVersion'] as int,
        rootFolderId: j['rootFolderId'] as String,
        updatedAt: j['updatedAt'] as String,
        updatedBy: j['updatedBy'] as String?,
        profiles: (j['profiles'] as List).cast<Map<String, dynamic>>().map(Profile.fromJson).toList(),
      );

  final int schemaVersion;
  final String rootFolderId;
  final String updatedAt;
  final String? updatedBy;
  final List<Profile> profiles;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'rootFolderId': rootFolderId,
        'updatedAt': updatedAt,
        if (updatedBy != null) 'updatedBy': updatedBy,
        'profiles': profiles.map((p) => p.toJson()).toList(),
      };
}
