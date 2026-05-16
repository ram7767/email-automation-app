import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/providers.dart';
import 'package:email_automation/core/gmail/send_queue.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements AuthRepository {}

class _MockDrive extends Mock implements DriveClient {}

class _MockSentLog extends Mock implements SentLogRepository {}

class _InMemoryStorage implements SendQueueStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
  @override
  Future<void> delete() async => value = null;
}

void main() {
  test('gmailClientProvider returns an HttpGmailClient using auth', () {
    final auth = _MockAuth();
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(auth),
    ]);
    addTearDown(container.dispose);

    final client = container.read(gmailClientProvider);
    expect(client, isA<HttpGmailClient>());
  });

  test('sendQueueStorageProvider returns a SendQueueStorage', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final storage = container.read(sendQueueStorageProvider);
    expect(storage, isA<SendQueueStorage>());
  });

  test('sendQueueProvider wires storage, gmail, drive, and sentLog', () {
    final auth = _MockAuth();
    final drive = _MockDrive();
    final sentLog = _MockSentLog();
    final storage = _InMemoryStorage();

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      driveClientProvider.overrideWithValue(drive),
      sentLogRepositoryProvider.overrideWithValue(sentLog),
      sendQueueStorageProvider.overrideWithValue(storage),
    ]);
    addTearDown(container.dispose);

    final queue = container.read(sendQueueProvider);
    expect(queue, isA<SendQueue>());
    expect(queue.current, isEmpty);
  });

  test('sendQueueStreamProvider exposes the queue stream', () async {
    final auth = _MockAuth();
    final drive = _MockDrive();
    final sentLog = _MockSentLog();
    final storage = _InMemoryStorage();

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      driveClientProvider.overrideWithValue(drive),
      sentLogRepositoryProvider.overrideWithValue(sentLog),
      sendQueueStorageProvider.overrideWithValue(storage),
    ]);
    addTearDown(container.dispose);

    final initial = await container.read(sendQueueStreamProvider.future);
    expect(initial, isEmpty);
  });
}
