import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/send_job.dart';
import 'package:email_automation/core/gmail/send_queue.dart';
import 'package:email_automation/core/sent_log/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final gmailClientProvider = Provider<GmailClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return HttpGmailClient(auth: auth);
});

final sendQueueStorageProvider = Provider<SendQueueStorage>((ref) {
  return SecureSendQueueStorage();
});

final sendQueueProvider = Provider<SendQueue>((ref) {
  final queue = SendQueue(
    storage: ref.watch(sendQueueStorageProvider),
    gmail: ref.watch(gmailClientProvider),
    drive: ref.watch(driveClientProvider),
    sentLog: ref.watch(sentLogRepositoryProvider),
  );
  ref.onDispose(queue.dispose);
  return queue;
});

final sendQueueStreamProvider = StreamProvider<List<SendJob>>((ref) {
  final queue = ref.watch(sendQueueProvider);
  return queue.stream;
});
