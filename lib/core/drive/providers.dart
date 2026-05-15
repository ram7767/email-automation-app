import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/drive/drive_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final driveClientProvider = Provider<DriveClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return DriveClient(auth: auth);
});

final driveBootstrapProvider = FutureProvider<BootstrappedDrive>((ref) async {
  final client = ref.watch(driveClientProvider);
  return client.ensureRoot();
});
