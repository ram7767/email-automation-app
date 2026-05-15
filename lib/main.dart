import 'dart:io' show Platform;

import 'package:email_automation/app.dart';
import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/send_queue.dart';
import 'package:email_automation/core/sent_log/sent_log_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

const sendQueueWorkName = 'processSendQueue';

@pragma('vm:entry-point')
void workManagerCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != sendQueueWorkName) return true;
    try {
      final auth = AuthRepository();
      final drive = DriveClient(auth: auth);
      final sentLog = SentLogRepository(drive);
      final gmail = HttpGmailClient(auth: auth);
      final queue = SendQueue(
        storage: SecureSendQueueStorage(),
        gmail: gmail,
        drive: drive,
        sentLog: sentLog,
      );
      await queue.hydrate();
      // Give the queue a short window to drain.
      await Future<void>.delayed(const Duration(seconds: 25));
      await queue.dispose();
      drive.dispose();
      auth.dispose();
    } on Object {
      return false;
    }
    return true;
  });
}

Future<void> _initWorkManager() async {
  if (kIsWeb) return;
  if (!Platform.isAndroid) return;
  await Workmanager().initialize(workManagerCallbackDispatcher);
  await Workmanager().registerPeriodicTask(
    sendQueueWorkName,
    sendQueueWorkName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(
      networkType: NetworkType.connected,
      requiresBatteryNotLow: true,
    ),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await _initWorkManager();
  } on Object {
    // Best-effort. App should still run if WorkManager fails to register.
  }
  runApp(const ProviderScope(child: EmailAutomationApp()));
}
