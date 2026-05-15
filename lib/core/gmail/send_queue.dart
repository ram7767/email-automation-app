import 'dart:async';
import 'dart:convert';

import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/sent_entry.dart';
import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/send_job.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';

const sendQueueStorageKey = 'send_queue.v1';
const _maxAttempts = 5;
const _interSendThrottle = Duration(milliseconds: 600);

class _Tick {
  const _Tick();
}

abstract class SendQueueStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureSendQueueStorage implements SendQueueStorage {
  SecureSendQueueStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: sendQueueStorageKey);

  @override
  Future<void> write(String value) =>
      _storage.write(key: sendQueueStorageKey, value: value);

  @override
  Future<void> delete() => _storage.delete(key: sendQueueStorageKey);
}

class InMemorySendQueueStorage implements SendQueueStorage {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  @override
  Future<void> delete() async => _value = null;
}

class SendQueue {
  SendQueue({
    required SendQueueStorage storage,
    required GmailClient gmail,
    required DriveClient drive,
    required SentLogRepository sentLog,
    Uuid? uuid,
    DateTime Function()? clock,
    Future<void> Function(Duration)? throttle,
  })  : _storage = storage,
        _gmail = gmail,
        _drive = drive,
        _sentLog = sentLog,
        _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _throttle = throttle ?? Future.delayed;

  final SendQueueStorage _storage;
  final GmailClient _gmail;
  final DriveClient _drive;
  final SentLogRepository _sentLog;
  final Uuid _uuid;
  final DateTime Function() _clock;
  final Future<void> Function(Duration) _throttle;

  final BehaviorSubject<List<SendJob>> _subject =
      BehaviorSubject<List<SendJob>>.seeded(const []);
  final StreamController<_Tick> _ticks = StreamController<_Tick>.broadcast();
  StreamSubscription<void>? _processorSub;
  bool _hydrated = false;

  Stream<List<SendJob>> get stream => _subject.stream;
  List<SendJob> get current => _subject.value;

  Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    final raw = await _storage.read();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = (jsonDecode(raw) as List)
            .cast<Map<String, dynamic>>()
            .map(SendJob.fromJson)
            .toList();
        _subject.add(_sortByCreatedAt(list));
      } on Object {
        _subject.add(const []);
      }
    }
    _startProcessor();
    if (_subject.value.any((j) => j.status == SendJobStatus.queued)) {
      _kick();
    }
  }

  void _startProcessor() {
    _processorSub ??= _ticks.stream
        .asyncMap<void>((_) => _processNext())
        .listen((_) {});
  }

  void _kick() {
    if (!_ticks.isClosed) _ticks.add(const _Tick());
  }

  Future<void> enqueue({
    required String to,
    required String subject,
    required String bodyText,
    required String profileId,
    required String profileName,
    required String categoryId,
    required String categoryName,
    required List<SendJobAttachmentRef> attachments,
    String? bodyHtml,
    String? sourceUrl,
  }) async {
    final job = SendJob(
      id: _uuid.v4(),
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
      createdAt: _clock().toIso8601String(),
    );
    await _persistAdd(job);
    _kick();
  }

  Future<void> enqueueJob(SendJob job) async {
    await _persistAdd(job);
    _kick();
  }

  Future<void> cancel(String jobId) async {
    final next = [
      for (final j in _subject.value)
        if (j.id != jobId) j,
    ];
    _subject.add(next);
    await _persist();
  }

  Future<void> retry(String jobId) async {
    final next = [
      for (final j in _subject.value)
        if (j.id == jobId)
          j.copyWith(
            status: SendJobStatus.queued,
            attempts: 0,
            clearLastError: true,
          )
        else
          j,
    ];
    _subject.add(_sortByCreatedAt(next));
    await _persist();
    _kick();
  }

  Future<void> _persistAdd(SendJob job) async {
    _subject.add(_sortByCreatedAt([..._subject.value, job]));
    await _persist();
  }

  Future<void> _persist() async {
    final list = _subject.value.map((j) => j.toJson()).toList();
    await _storage.write(jsonEncode(list));
  }

  Future<void> _processNext() async {
    final job = _firstQueued();
    if (job == null) return;
    final sending = job.copyWith(status: SendJobStatus.sending);
    _replace(sending);
    await _persist();

    try {
      final attachments = <EmailAttachment>[];
      for (final ref in sending.attachments) {
        final bytes = await _drive.downloadFileBytes(ref.fileId);
        attachments.add(EmailAttachment(
          filename: ref.filename,
          mimeType: ref.mimeType,
          bytes: bytes,
          resumeId: ref.resumeId,
        ));
      }
      final result = await _gmail.sendApplicationEmail(
        to: sending.to,
        subject: sending.subject,
        bodyText: sending.bodyText,
        bodyHtml: sending.bodyHtml,
        attachments: attachments,
        profileName: sending.profileName,
        categoryName: sending.categoryName,
        sourceUrl: sending.sourceUrl,
      );
      final firstAttachment =
          sending.attachments.isEmpty ? null : sending.attachments.first;
      await _sentLog.append(SentEntry(
        id: _uuid.v4(),
        sentAt: _clock().toIso8601String(),
        profileName: sending.profileName,
        categoryName: sending.categoryName,
        recipientHash: result.recipientHash,
        gmailMessageId: result.gmailMessageId,
        gmailThreadId: result.gmailThreadId,
        client: SentClient.flutterApp,
        resumeName: firstAttachment?.filename,
        subject: sending.subject,
        sourceUrl: sending.sourceUrl,
      ));
      _replace(sending.copyWith(
        status: SendJobStatus.sent,
        sentAt: _clock().toIso8601String(),
        gmailMessageId: result.gmailMessageId,
        clearLastError: true,
      ));
      await _persist();
    } on Object catch (e) {
      final attempts = sending.attempts + 1;
      if (attempts >= _maxAttempts) {
        _replace(sending.copyWith(
          status: SendJobStatus.failed,
          attempts: attempts,
          lastError: e.toString(),
        ));
      } else {
        _replace(sending.copyWith(
          status: SendJobStatus.queued,
          attempts: attempts,
          lastError: e.toString(),
        ));
      }
      await _persist();
    }

    await _throttle(_interSendThrottle);
    if (_firstQueued() != null) _kick();
  }

  SendJob? _firstQueued() {
    for (final j in _subject.value) {
      if (j.status == SendJobStatus.queued) return j;
    }
    return null;
  }

  void _replace(SendJob job) {
    _subject.add([
      for (final j in _subject.value)
        if (j.id == job.id) job else j,
    ]);
  }

  List<SendJob> _sortByCreatedAt(List<SendJob> jobs) {
    return [...jobs]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> dispose() async {
    await _processorSub?.cancel();
    await _ticks.close();
    await _subject.close();
  }
}
