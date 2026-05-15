class SchemaException implements Exception {
  SchemaException(this.message);
  final String message;
  @override
  String toString() => 'SchemaException: $message';
}

enum SentClient {
  extension('extension'),
  flutterApp('flutter-app');

  const SentClient(this.wire);
  final String wire;

  static SentClient fromWire(String value) {
    for (final c in SentClient.values) {
      if (c.wire == value) return c;
    }
    throw SchemaException('unknown client: $value');
  }
}

class SentEntry {
  SentEntry({
    required this.id,
    required this.sentAt,
    required this.profileName,
    required this.categoryName,
    required this.recipientHash,
    required this.gmailMessageId,
    required this.client,
    this.resumeName,
    this.subject,
    this.gmailThreadId,
    this.sourceUrl,
  });

  factory SentEntry.fromJson(Map<String, dynamic> j) {
    _validateAdditionalProperties(j, _allowedKeys);
    _requireString(j, 'id');
    _requireString(j, 'sentAt');
    _requireString(j, 'profileName');
    _requireString(j, 'categoryName');
    _requireString(j, 'recipientHash');
    _requireString(j, 'gmailMessageId');
    _requireString(j, 'client');
    _validateRecipientHash(j['recipientHash'] as String);

    final subjectValue = j['subject'];
    if (subjectValue != null) {
      if (subjectValue is! String) {
        throw SchemaException('subject must be a string');
      }
      if (subjectValue.length > 200) {
        throw SchemaException('subject exceeds maxLength 200');
      }
    }

    return SentEntry(
      id: j['id'] as String,
      sentAt: j['sentAt'] as String,
      profileName: j['profileName'] as String,
      categoryName: j['categoryName'] as String,
      recipientHash: j['recipientHash'] as String,
      gmailMessageId: j['gmailMessageId'] as String,
      client: SentClient.fromWire(j['client'] as String),
      resumeName: j['resumeName'] as String?,
      subject: subjectValue as String?,
      gmailThreadId: j['gmailThreadId'] as String?,
      sourceUrl: j['sourceUrl'] as String?,
    );
  }

  final String id;
  final String sentAt;
  final String profileName;
  final String categoryName;
  final String? resumeName;
  final String recipientHash;
  final String? subject;
  final String gmailMessageId;
  final String? gmailThreadId;
  final SentClient client;
  final String? sourceUrl;

  static const _allowedKeys = {
    'id',
    'sentAt',
    'profileName',
    'categoryName',
    'resumeName',
    'recipientHash',
    'subject',
    'gmailMessageId',
    'gmailThreadId',
    'client',
    'sourceUrl',
  };

  static final _hashRegex = RegExp(r'^[a-f0-9]{8}$');

  DateTime get sentAtUtc => DateTime.parse(sentAt).toUtc();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'sentAt': sentAt,
        'profileName': profileName,
        'categoryName': categoryName,
        if (resumeName != null) 'resumeName': resumeName,
        'recipientHash': recipientHash,
        if (subject != null) 'subject': subject,
        'gmailMessageId': gmailMessageId,
        if (gmailThreadId != null) 'gmailThreadId': gmailThreadId,
        'client': client.wire,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
      };

  static void _requireString(Map<String, dynamic> j, String key) {
    if (!j.containsKey(key) || j[key] == null) {
      throw SchemaException('missing required field: $key');
    }
    if (j[key] is! String) {
      throw SchemaException('field $key must be a string');
    }
  }

  static void _validateRecipientHash(String value) {
    if (!_hashRegex.hasMatch(value)) {
      throw SchemaException(r'recipientHash must match ^[a-f0-9]{8}$');
    }
  }

  static void _validateAdditionalProperties(
    Map<String, dynamic> j,
    Set<String> allowed,
  ) {
    for (final k in j.keys) {
      if (!allowed.contains(k)) {
        throw SchemaException('unknown property: $k');
      }
    }
  }
}

class SentEmailsLog {
  SentEmailsLog({
    required this.schemaVersion,
    required this.currentShard,
    required this.entries,
  });

  factory SentEmailsLog.fromJson(Map<String, dynamic> j) =>
      SentEmailsLog.validate(j);

  factory SentEmailsLog.empty({DateTime? now}) {
    final shard = shardNameFor(now ?? DateTime.now().toUtc());
    return SentEmailsLog(
      schemaVersion: currentSchemaVersion,
      currentShard: shard,
      entries: const [],
    );
  }

  factory SentEmailsLog.validate(Map<String, dynamic> j) {
    _validateAdditionalProperties(j, _allowedKeys);
    if (!j.containsKey('schemaVersion')) {
      throw SchemaException('missing required field: schemaVersion');
    }
    final sv = j['schemaVersion'];
    if (sv is! int) {
      throw SchemaException('schemaVersion must be an integer');
    }
    if (sv != currentSchemaVersion) {
      throw SchemaException(
        'unsupported schemaVersion: $sv (expected $currentSchemaVersion)',
      );
    }
    if (!j.containsKey('currentShard')) {
      throw SchemaException('missing required field: currentShard');
    }
    final shard = j['currentShard'];
    if (shard is! String || shard.isEmpty) {
      throw SchemaException('currentShard must be a non-empty string');
    }
    if (!j.containsKey('entries')) {
      throw SchemaException('missing required field: entries');
    }
    final entriesRaw = j['entries'];
    if (entriesRaw is! List) {
      throw SchemaException('entries must be an array');
    }
    final entries = <SentEntry>[];
    for (var i = 0; i < entriesRaw.length; i++) {
      final raw = entriesRaw[i];
      if (raw is! Map) {
        throw SchemaException('entries[$i] must be an object');
      }
      entries.add(SentEntry.fromJson(Map<String, dynamic>.from(raw)));
    }
    return SentEmailsLog(
      schemaVersion: sv,
      currentShard: shard,
      entries: entries,
    );
  }

  static const int currentSchemaVersion = 1;
  static const _allowedKeys = {'schemaVersion', 'currentShard', 'entries'};

  final int schemaVersion;
  final String currentShard;
  final List<SentEntry> entries;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schemaVersion': schemaVersion,
        'currentShard': currentShard,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  SentEmailsLog copyWith({String? currentShard, List<SentEntry>? entries}) =>
      SentEmailsLog(
        schemaVersion: schemaVersion,
        currentShard: currentShard ?? this.currentShard,
        entries: entries ?? this.entries,
      );

  static String shardNameFor(DateTime when) {
    final utc = when.toUtc();
    final mm = utc.month.toString().padLeft(2, '0');
    return 'sent_emails_${utc.year}-$mm.json';
  }

  static void _validateAdditionalProperties(
    Map<String, dynamic> j,
    Set<String> allowed,
  ) {
    for (final k in j.keys) {
      if (!allowed.contains(k)) {
        throw SchemaException('unknown property: $k');
      }
    }
  }
}
