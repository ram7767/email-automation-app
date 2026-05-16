import 'dart:convert';
import 'dart:typed_data';

import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:email_automation/core/gmail/mime_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MimeBuilder.build', () {
    test('produces multipart/mixed with alternative + attachment', () {
      final bytes = buildMime(
        to: 'recruiter@example.com',
        subject: 'Application',
        bodyText: 'Hello there',
        attachments: [
          EmailAttachment(
            filename: 'resume.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList([1, 2, 3]),
          ),
        ],
      );
      final text = utf8.decode(bytes);
      expect(text, contains('To: recruiter@example.com'));
      expect(text, contains('Subject: Application'));
      expect(text, contains('multipart/mixed'));
      expect(text, contains('multipart/alternative'));
      expect(text, contains('text/plain'));
      expect(text, contains('text/html'));
      expect(text, contains('application/pdf'));
      expect(text, contains('resume.pdf'));
    });

    test('emits CRLF line endings only', () {
      final bytes = buildMime(
        to: 'r@example.com',
        subject: 'CRLF check',
        bodyText: 'line1\nline2\nline3',
        attachments: const [],
      );
      final text = utf8.decode(bytes);
      // No bare LFs.
      final loneLfRegex = RegExp(r'(?<!\r)\n');
      expect(loneLfRegex.hasMatch(text), isFalse);
      expect(text.contains('\r\n'), isTrue);
    });

    test('encodes non-ASCII subjects as RFC 2047 encoded-words', () {
      final bytes = buildMime(
        to: 'r@example.com',
        subject: 'Café résumé — naïve façade',
        bodyText: 'body',
        attachments: const [],
      );
      final text = utf8.decode(bytes);
      // The encoded-word format wraps the subject in =?charset?Q?...?= or
      // =?charset?B?...?=
      expect(text.contains(RegExp(r'Subject:.*=\?[^?]+\?[BbQq]\?')), isTrue);
      // The literal non-ASCII characters must NOT appear in the rendered
      // subject header — they must be encoded.
      final headerEnd = text.indexOf('\r\n\r\n');
      final headers = headerEnd > 0 ? text.substring(0, headerEnd) : text;
      expect(headers.contains('Café'), isFalse);
    });

    test('handles a 1MB attachment without throwing', () {
      final big = Uint8List(1024 * 1024);
      for (var i = 0; i < big.length; i++) {
        big[i] = i % 256;
      }
      final bytes = buildMime(
        to: 'r@example.com',
        subject: 'Big',
        bodyText: 'see attached',
        attachments: [
          EmailAttachment(
            filename: 'big.bin',
            mimeType: 'application/octet-stream',
            bytes: big,
          ),
        ],
      );
      // The MIME output should be at least the input bytes' base64
      // expansion (~1.37 MB).
      expect(bytes.length, greaterThan(1024 * 1024));
      final text = utf8.decode(bytes);
      expect(text, contains('big.bin'));
      expect(text, contains('application/octet-stream'));
    });

    test('uses HTML body when provided instead of derived plaintext', () {
      final bytes = buildMime(
        to: 'r@example.com',
        subject: 'HTML',
        bodyText: 'plain version',
        bodyHtml: '<h1>Custom HTML</h1>',
        attachments: const [],
      );
      final text = utf8.decode(bytes);
      expect(text, contains('plain version'));
      expect(text, contains('<h1>Custom HTML</h1>'));
    });

    test('handles a tiny attachment (single byte)', () {
      final bytes = buildMime(
        to: 'r@example.com',
        subject: 'Tiny',
        bodyText: 'tiny',
        attachments: [
          EmailAttachment(
            filename: 'a.bin',
            mimeType: 'application/octet-stream',
            bytes: Uint8List.fromList([42]),
          ),
        ],
      );
      final text = utf8.decode(bytes);
      expect(text, contains('a.bin'));
      // Base64 of 42 == 0x2A is "Kg==".
      expect(text, contains('Kg=='));
    });
  });
}
