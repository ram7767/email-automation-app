// Phase B6.1 follow-up — not yet implemented.
//
// This file is a placeholder for the iOS BGProcessingTask that will drain the
// outgoing send-queue while the app is suspended. The matching Android path
// uses `workmanager`; iOS needs `BGTaskScheduler` (registered identifier:
// `com.ratnakar.email_automation.send_queue`, declared in
// `ios/Runner/Info.plist` under `BGTaskSchedulerPermittedIdentifiers`).
//
// TODO(B6.1): wire up iOS BGProcessingTask. Steps:
//   1. Pick a plugin: either `flutter_background_service` (cross-platform
//      foreground service style) or write a thin Swift bridge in
//      `ios/Runner/AppDelegate.swift` that registers `BGProcessingTaskRequest`
//      and forwards completion to a `MethodChannel`.
//   2. From `lib/main.dart`, on `Platform.isIOS`, call
//      `IosBackgroundSender.register()` instead of the workmanager block.
//   3. The handler should drain the persisted queue (`lib/core/sent_log/...`)
//      via the same `GmailClient` the foreground UI uses.
//
// Until then this stub throws if anyone tries to wire it up, so a missing
// implementation can't silently no-op in production.

class IosBackgroundSender {
  const IosBackgroundSender._();

  /// Registers the BGProcessingTask handler with iOS.
  ///
  /// Must be called from `main()` before `runApp` on iOS only.
  static Future<void> register() async {
    throw UnimplementedError(
      'iOS background sends not yet implemented (Phase B6.1). '
      'See lib/core/gmail/ios_background.dart for the TODO list.',
    );
  }

  /// Schedules the next BGProcessingTask submission.
  ///
  /// Called after the app enqueues new outgoing messages so iOS knows to wake
  /// us when network + power conditions are favourable.
  static Future<void> schedule() async {
    throw UnimplementedError(
      'iOS background sends not yet implemented (Phase B6.1). '
      'See lib/core/gmail/ios_background.dart for the TODO list.',
    );
  }
}
