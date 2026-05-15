enum SendJobStatus {
  queued('queued'),
  sending('sending'),
  sent('sent'),
  failed('failed');

  const SendJobStatus(this.wire);
  final String wire;

  static SendJobStatus fromWire(String value) {
    for (final s in SendJobStatus.values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError('unknown SendJobStatus: $value');
  }
}

class SendJobAttachmentRef {
  const SendJobAttachmentRef({
    required this.resumeId,
    required this.fileId,
    required this.filename,
    required this.mimeType,
  });

  factory SendJobAttachmentRef.fromJson(Map<String, dynamic> j) =>
      SendJobAttachmentRef(
        resumeId: j['resumeId'] as String,
        fileId: j['fileId'] as String,
        filename: j['filename'] as String,
        mimeType: j['mimeType'] as String,
      );

  final String resumeId;
  final String fileId;
  final String filename;
  final String mimeType;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'resumeId': resumeId,
        'fileId': fileId,
        'filename': filename,
        'mimeType': mimeType,
      };
}

class SendJob {
  SendJob({
    required this.id,
    required this.to,
    required this.subject,
    required this.bodyText,
    required this.attachments,
    required this.profileId,
    required this.profileName,
    required this.categoryId,
    required this.categoryName,
    required this.createdAt,
    this.bodyHtml,
    this.sourceUrl,
    this.status = SendJobStatus.queued,
    this.attempts = 0,
    this.lastError,
    this.sentAt,
    this.gmailMessageId,
  });

  factory SendJob.fromJson(Map<String, dynamic> j) => SendJob(
        id: j['id'] as String,
        to: j['to'] as String,
        subject: j['subject'] as String,
        bodyText: j['bodyText'] as String,
        bodyHtml: j['bodyHtml'] as String?,
        attachments: ((j['attachments'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(SendJobAttachmentRef.fromJson)
            .toList(),
        profileId: j['profileId'] as String,
        profileName: j['profileName'] as String,
        categoryId: j['categoryId'] as String,
        categoryName: j['categoryName'] as String,
        sourceUrl: j['sourceUrl'] as String?,
        status: SendJobStatus.fromWire(j['status'] as String),
        attempts: (j['attempts'] as int?) ?? 0,
        lastError: j['lastError'] as String?,
        createdAt: j['createdAt'] as String,
        sentAt: j['sentAt'] as String?,
        gmailMessageId: j['gmailMessageId'] as String?,
      );

  final String id;
  final String to;
  final String subject;
  final String bodyText;
  final String? bodyHtml;
  final List<SendJobAttachmentRef> attachments;
  final String profileId;
  final String profileName;
  final String categoryId;
  final String categoryName;
  final String? sourceUrl;
  final SendJobStatus status;
  final int attempts;
  final String? lastError;
  final String createdAt;
  final String? sentAt;
  final String? gmailMessageId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'to': to,
        'subject': subject,
        'bodyText': bodyText,
        if (bodyHtml != null) 'bodyHtml': bodyHtml,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'profileId': profileId,
        'profileName': profileName,
        'categoryId': categoryId,
        'categoryName': categoryName,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        'status': status.wire,
        'attempts': attempts,
        if (lastError != null) 'lastError': lastError,
        'createdAt': createdAt,
        if (sentAt != null) 'sentAt': sentAt,
        if (gmailMessageId != null) 'gmailMessageId': gmailMessageId,
      };

  SendJob copyWith({
    SendJobStatus? status,
    int? attempts,
    String? lastError,
    bool clearLastError = false,
    String? sentAt,
    String? gmailMessageId,
  }) =>
      SendJob(
        id: id,
        to: to,
        subject: subject,
        bodyText: bodyText,
        bodyHtml: bodyHtml,
        attachments: attachments,
        profileId: profileId,
        profileName: profileName,
        categoryId: categoryId,
        categoryName: categoryName,
        sourceUrl: sourceUrl,
        status: status ?? this.status,
        attempts: attempts ?? this.attempts,
        lastError: clearLastError ? null : (lastError ?? this.lastError),
        createdAt: createdAt,
        sentAt: sentAt ?? this.sentAt,
        gmailMessageId: gmailMessageId ?? this.gmailMessageId,
      );
}
