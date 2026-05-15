const _chromeWebStoreBase = 'https://chromewebstore.google.com/detail/';

const String defaultExtensionId = 'ldbofaaihbjefjigcpaomabfhbiolbge';
const String defaultGithubReleasesUrl =
    'https://github.com/ram7767/email-automation-extension/releases/latest';

String buildExtensionInstallUrl({
  required bool extensionPublished,
  String? extensionId,
  String? githubReleasesUrl,
}) {
  if (extensionPublished) {
    final id = (extensionId ?? '').trim();
    if (id.isEmpty) {
      throw ArgumentError(
        'extensionId is required when extensionPublished is true',
      );
    }
    return '$_chromeWebStoreBase$id';
  }
  final fallback = (githubReleasesUrl ?? '').trim();
  if (fallback.isEmpty) {
    throw ArgumentError(
      'githubReleasesUrl is required when extensionPublished is false',
    );
  }
  return fallback;
}
