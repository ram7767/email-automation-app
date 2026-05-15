import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no widget under lib/features/profiles references sent_emails.json', () {
    const root = 'lib/features/profiles';
    final dir = Directory(root);
    expect(dir.existsSync(), isTrue, reason: 'expected $root to exist');
    final offenders = <String>[];
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final body = entity.readAsStringSync();
        if (body.contains('sent_emails.json')) {
          offenders.add(entity.path);
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'profile feature must not depend on sent-mail history; offenders: $offenders');
  });
}
