import 'dart:async';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/sent_entry.dart';

const _sentEmailsFile = 'sent_emails.json';
const _maxEntriesPerShard = 500;
const _maxAppendAttempts = 3;

class SentLogRepository {
  SentLogRepository(this._client, {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final DriveClient _client;
  final DateTime Function() _clock;

  SentEmailsLog? _cache;
  String? _cacheFileId;
  String? _cacheEtag;

  SentEmailsLog? get cached => _cache;

  Future<SentEmailsLog> read() async {
    final fileId = await _client.findMetadataFile(_sentEmailsFile);
    if (fileId == null) {
      final empty = SentEmailsLog.empty(now: _clock());
      _cache = empty;
      _cacheFileId = null;
      _cacheEtag = null;
      return empty;
    }
    final res = await _client.readMetadataJson(fileId);
    final log = SentEmailsLog.validate(res.value);
    _cache = log;
    _cacheFileId = fileId;
    _cacheEtag = res.etag;
    return log;
  }

  Future<List<SentEntry>> readAllShards({int? maxShards}) async {
    if (maxShards != null && maxShards <= 0) return const [];
    final root = await read();
    final all = <SentEntry>[...root.entries];

    final visited = <String>{};
    var shardsLoaded = 1;
    var cursor = _previousMonthShard(root.currentShard);
    while (cursor != null) {
      if (maxShards != null && shardsLoaded >= maxShards) break;
      if (!visited.add(cursor)) break;
      final shardId = await _client.findMetadataFile(cursor);
      if (shardId == null) break;
      final shard = await _client.readMetadataJson(shardId);
      final entries = _parseShardEntries(shard.value);
      all.addAll(entries);
      shardsLoaded++;
      cursor = _previousMonthShard(cursor);
    }

    all.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return all;
  }

  Future<void> append(SentEntry entry) async {
    Object? lastError;
    for (var attempt = 0; attempt < _maxAppendAttempts; attempt++) {
      try {
        await _attemptAppend(entry);
        return;
      } on PreconditionFailedException catch (e) {
        lastError = e;
        _cache = null;
        _cacheEtag = null;
      }
    }
    throw ConcurrentModificationException(
      'sent_emails.json: $lastError after $_maxAppendAttempts attempts',
    );
  }

  Future<void> _attemptAppend(SentEntry entry) async {
    final current = await read();
    final fileId = _cacheFileId;
    final etag = _cacheEtag;

    if (fileId == null) {
      final shard = SentEmailsLog.shardNameFor(_clock());
      final next = SentEmailsLog(
        schemaVersion: SentEmailsLog.currentSchemaVersion,
        currentShard: shard,
        entries: [entry],
      );
      final newId = await _client.createMetadataJson(_sentEmailsFile, next.toJson());
      _cache = next;
      _cacheFileId = newId;
      _cacheEtag = null;
      return;
    }

    if (current.entries.length >= _maxEntriesPerShard) {
      final newShardName = SentEmailsLog.shardNameFor(_clock());
      // Roll: archive current entries to a new shard file, then leave the
      // root pointer pointing at the new shard with the new entry.
      final archive = SentEmailsLog(
        schemaVersion: SentEmailsLog.currentSchemaVersion,
        currentShard: current.currentShard,
        entries: current.entries,
      );
      await _client.createMetadataJson(current.currentShard, archive.toJson());

      final next = SentEmailsLog(
        schemaVersion: SentEmailsLog.currentSchemaVersion,
        currentShard: newShardName,
        entries: [entry],
      );
      final result = await _client.patchMetadataJson(
        fileId,
        next.toJson(),
        ifMatch: etag,
      );
      _cache = next;
      _cacheEtag = result.etag;
      return;
    }

    final next = SentEmailsLog(
      schemaVersion: current.schemaVersion,
      currentShard: current.currentShard,
      entries: [...current.entries, entry],
    );
    final result = await _client.patchMetadataJson(
      fileId,
      next.toJson(),
      ifMatch: etag,
    );
    _cache = next;
    _cacheEtag = result.etag;
  }

  Stream<SentEmailsLog> watch({
    Duration pollInterval = const Duration(seconds: 60),
  }) {
    late StreamController<SentEmailsLog> controller;
    Timer? timer;
    var closed = false;

    Future<void> tick() async {
      if (closed) return;
      try {
        final fresh = await read();
        if (!closed) controller.add(fresh);
      } on Object catch (e, st) {
        if (!closed) controller.addError(e, st);
      }
    }

    controller = StreamController<SentEmailsLog>(
      onListen: () {
        final c = _cache;
        if (c != null) controller.add(c);
        unawaited(tick());
        timer = Timer.periodic(pollInterval, (_) => unawaited(tick()));
      },
      onCancel: () async {
        closed = true;
        timer?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  List<SentEntry> _parseShardEntries(Map<String, dynamic> value) {
    final raw = value['entries'];
    if (raw is! List) {
      throw SchemaException('shard entries must be an array');
    }
    final out = <SentEntry>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map) {
        throw SchemaException('shard entries[$i] must be an object');
      }
      out.add(SentEntry.fromJson(Map<String, dynamic>.from(item)));
    }
    return out;
  }

  static final _shardNameRegex =
      RegExp(r'^sent_emails_(\d{4})-(\d{2})\.json$');

  String? _previousMonthShard(String shardName) {
    final m = _shardNameRegex.firstMatch(shardName);
    if (m == null) return null;
    final year = int.parse(m.group(1)!);
    final month = int.parse(m.group(2)!);
    final prevYear = month == 1 ? year - 1 : year;
    final prevMonth = month == 1 ? 12 : month - 1;
    final mm = prevMonth.toString().padLeft(2, '0');
    return 'sent_emails_$prevYear-$mm.json';
  }
}
