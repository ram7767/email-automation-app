import 'package:email_automation/core/install/install_url_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildExtensionInstallUrl', () {
    test('returns Chrome Web Store URL when published with id', () {
      final url = buildExtensionInstallUrl(
        extensionPublished: true,
        extensionId: defaultExtensionId,
        githubReleasesUrl: defaultGithubReleasesUrl,
      );
      expect(
        url,
        'https://chromewebstore.google.com/detail/$defaultExtensionId',
      );
    });

    test('returns GitHub releases URL when not published', () {
      final url = buildExtensionInstallUrl(
        extensionPublished: false,
        extensionId: defaultExtensionId,
        githubReleasesUrl: defaultGithubReleasesUrl,
      );
      expect(url, defaultGithubReleasesUrl);
    });

    test('throws when published but extensionId missing', () {
      expect(
        () => buildExtensionInstallUrl(
          extensionPublished: true,
          githubReleasesUrl: defaultGithubReleasesUrl,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when published with empty extensionId', () {
      expect(
        () => buildExtensionInstallUrl(
          extensionPublished: true,
          extensionId: '   ',
          githubReleasesUrl: defaultGithubReleasesUrl,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when not published and githubReleasesUrl missing', () {
      expect(
        () => buildExtensionInstallUrl(
          extensionPublished: false,
          extensionId: defaultExtensionId,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws when both inputs are unset', () {
      expect(
        () => buildExtensionInstallUrl(extensionPublished: false),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => buildExtensionInstallUrl(extensionPublished: true),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
