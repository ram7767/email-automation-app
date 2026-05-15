import 'package:email_automation/core/auth/providers.dart';
import 'package:email_automation/core/drive/drive_client.dart';
import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/profiles_repository.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final driveClientProvider = Provider<DriveClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final client = DriveClient(auth: auth);
  ref.onDispose(client.dispose);
  return client;
});

final driveBootstrapProvider = FutureProvider<BootstrappedDrive>((ref) async {
  final client = ref.watch(driveClientProvider);
  return client.ensureRoot();
});

final profilesRepositoryProvider = Provider<ProfilesRepository>((ref) {
  final client = ref.watch(driveClientProvider);
  return ProfilesRepository(client);
});

final profileIndexStreamProvider = StreamProvider<ProfileIndex>((ref) {
  final repo = ref.watch(profilesRepositoryProvider);
  return repo.watch();
});

@immutable
class CategoriesByProfileArgs {
  const CategoriesByProfileArgs({required this.profileId});
  final String profileId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CategoriesByProfileArgs && other.profileId == profileId);

  @override
  int get hashCode => profileId.hashCode;
}

final categoriesByProfileProvider =
    Provider.family<List<Category>, CategoriesByProfileArgs>((ref, args) {
  final asyncIdx = ref.watch(profileIndexStreamProvider);
  return asyncIdx.maybeWhen(
    data: (idx) {
      for (final p in idx.profiles) {
        if (p.id == args.profileId) return p.categories;
      }
      return const <Category>[];
    },
    orElse: () => const <Category>[],
  );
});
