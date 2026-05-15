import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/token_store.dart';
import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:email_automation/core/gmail/gmail_client.dart';
import 'package:email_automation/core/gmail/mime_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

class _MemoryTokenStore implements TokenStore {
  String? _a = 'access-token';
  @override
  Future<String?> readAccessToken() async => _a;
  @override
  Future<String?> readIdToken() async => null;
  @override
  Future<void> writeAccessToken(String token) async => _a = token;
  @override
  Future<void> writeIdToken(String token) async {}
  @override
  Future<void> clear() async => _a = null;
}

class _StubAuth extends AuthRepository {
  _StubAuth()
      : super(
          googleSignIn: GoogleSignIn(scopes: const []),
          tokenStore: _MemoryTokenStore(),
        );
}

class _Recorded {
  _Recorded(this.options, this.body);
  final RequestOptions options;
  final String body;
}

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.responses);
  final List<ResponseBody Function(_Recorded)> responses;
  final List<_Recorded> calls = [];
  int _idx = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var body = '';
    if (requestStream != null) {
      final chunks = <int>[];
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
      body = utf8.decode(chunks);
    }
    final rec = _Recorded(options, body);
    calls.add(rec);
    if (_idx >= responses.length) {
      throw StateError('unexpected request #${_idx + 1}: ${options.method} ${options.uri}');
    }
    return responses[_idx++](rec);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body, {int status = 200}) {
  final bytes = utf8.encode(jsonEncode(body));
  return ResponseBody.fromBytes(
    bytes,
    status,
    headers: {
      'content-type': ['application/json; charset=utf-8'],
    },
  );
}

ResponseBody _text(String body, {int status = 200}) {
  final bytes = utf8.encode(body);
  return ResponseBody.fromBytes(bytes, status);
}

void main() {
  late _StubAuth auth;
  late List<Duration> sleeps;

  setUp(() {
    auth = _StubAuth();
    sleeps = [];
  });
  tearDown(() => auth.dispose());

  HttpGmailClient makeClient(_ScriptedAdapter adapter) {
    final dio = Dio()..httpClientAdapter = adapter;
    return HttpGmailClient(
      auth: auth,
      dio: dio,
      mimeBuilder: const MimeBuilder(),
      sleep: (d) async => sleeps.add(d),
    );
  }

  group('hashRecipient', () {
    test('lowercases and trims before hashing', () {
      final a = HttpGmailClient.hashRecipient('Foo@Example.com');
      final b = HttpGmailClient.hashRecipient('  foo@example.com  ');
      expect(a, b);
      expect(a.length, 8);
      expect(RegExp(r'^[a-f0-9]{8}$').hasMatch(a), isTrue);
    });

    test('different recipients yield different hashes', () {
      final a = HttpGmailClient.hashRecipient('a@example.com');
      final b = HttpGmailClient.hashRecipient('b@example.com');
      expect(a, isNot(equals(b)));
    });
  });

  group('sendApplicationEmail', () {
    test('happy path posts to gmail send and returns SendResult', () async {
      final adapter = _ScriptedAdapter([
        (_) => _json({'id': 'gm-1', 'threadId': 'th-1'}),
      ]);
      final client = makeClient(adapter);

      final result = await client.sendApplicationEmail(
        to: 'r@example.com',
        subject: 'Hi',
        bodyText: 'body',
        attachments: const [],
        profileName: 'Flutter',
        categoryName: 'Senior',
      );
      expect(result.gmailMessageId, 'gm-1');
      expect(result.gmailThreadId, 'th-1');
      expect(result.recipientHash, HttpGmailClient.hashRecipient('r@example.com'));
      expect(adapter.calls.length, 1);
      final call = adapter.calls.first;
      expect(call.options.uri.toString(),
          'https://www.googleapis.com/gmail/v1/users/me/messages/send');
      expect(call.options.method, 'POST');
      expect(call.options.headers['Authorization'], 'Bearer access-token');
      // Body should be JSON containing a base64url-encoded `raw` field.
      final parsed = jsonDecode(call.body) as Map<String, dynamic>;
      expect(parsed['raw'], isA<String>());
      // No '+' or '/' characters - base64url uses '-' and '_'.
      final raw = parsed['raw'] as String;
      expect(raw.contains('+'), isFalse);
      expect(raw.contains('/'), isFalse);
    });

    test('threadId falls back to messageId when missing in response',
        () async {
      final adapter = _ScriptedAdapter([
        (_) => _json({'id': 'gm-only'}),
      ]);
      final client = makeClient(adapter);
      final result = await client.sendApplicationEmail(
        to: 'r@example.com',
        subject: 'Hi',
        bodyText: 'body',
        attachments: const [],
        profileName: 'P',
        categoryName: 'C',
      );
      expect(result.gmailThreadId, 'gm-only');
    });

    test('429 retried with 1/2/4/8/16s backoff then succeeds', () async {
      final adapter = _ScriptedAdapter([
        (_) => _text('rate limited', status: 429),
        (_) => _text('rate limited', status: 429),
        (_) => _text('rate limited', status: 429),
        (_) => _json({'id': 'gm-late', 'threadId': 'th-late'}),
      ]);
      final client = makeClient(adapter);

      final result = await client.sendApplicationEmail(
        to: 'r@example.com',
        subject: 'Hi',
        bodyText: 'body',
        attachments: const [],
        profileName: 'P',
        categoryName: 'C',
      );
      expect(result.gmailMessageId, 'gm-late');
      // 3 retries before success → 3 sleeps with 1s, 2s, 4s.
      expect(sleeps.length, 3);
      expect(sleeps[0], const Duration(seconds: 1));
      expect(sleeps[1], const Duration(seconds: 2));
      expect(sleeps[2], const Duration(seconds: 4));
      expect(adapter.calls.length, 4);
    });

    test('exhausted retries -> QuotaExceededException', () async {
      final adapter = _ScriptedAdapter(
        List.generate(6, (_) => (req) => _text('429', status: 429)),
      );
      final client = makeClient(adapter);

      await expectLater(
        client.sendApplicationEmail(
          to: 'r@example.com',
          subject: 'Hi',
          bodyText: 'body',
          attachments: const [],
          profileName: 'P',
          categoryName: 'C',
        ),
        throwsA(isA<QuotaExceededException>()),
      );
      // 5 sleeps: 1, 2, 4, 8, 16
      expect(sleeps, [
        const Duration(seconds: 1),
        const Duration(seconds: 2),
        const Duration(seconds: 4),
        const Duration(seconds: 8),
        const Duration(seconds: 16),
      ]);
    });

    test('non-retryable 4xx (400) -> GmailException, no retry', () async {
      final adapter = _ScriptedAdapter([
        (_) => _text('bad', status: 400),
      ]);
      final client = makeClient(adapter);

      await expectLater(
        client.sendApplicationEmail(
          to: 'r@example.com',
          subject: 'Hi',
          bodyText: 'body',
          attachments: const [],
          profileName: 'P',
          categoryName: 'C',
        ),
        throwsA(isA<GmailException>()),
      );
      expect(sleeps, isEmpty);
    });

    test('recipient hash is computed even before send is attempted (logged)',
        () async {
      // Indirect: we can't intercept logs but the hash returned in the
      // exception message confirms hashing.
      final adapter = _ScriptedAdapter([
        (_) => _text('boom', status: 400),
      ]);
      final client = makeClient(adapter);

      try {
        await client.sendApplicationEmail(
          to: 'Recipient@Example.com',
          subject: 'Hi',
          bodyText: 'body',
          attachments: const [],
          profileName: 'P',
          categoryName: 'C',
        );
        fail('expected throw');
      } on GmailException catch (e) {
        final expected = HttpGmailClient.hashRecipient('Recipient@Example.com');
        expect(e.toString(), contains(expected));
      }
    });

    test('attaches an EmailAttachment in the rendered MIME', () async {
      String? capturedBody;
      final adapter = _ScriptedAdapter([
        (rec) {
          capturedBody = rec.body;
          return _json({'id': 'gm-att', 'threadId': 'th-att'});
        }
      ]);
      final client = makeClient(adapter);
      await client.sendApplicationEmail(
        to: 'r@example.com',
        subject: 'Hi',
        bodyText: 'body',
        attachments: [
          EmailAttachment(
            filename: 'r.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList(List.filled(4, 65)),
          ),
        ],
        profileName: 'P',
        categoryName: 'C',
      );
      final parsed = jsonDecode(capturedBody!) as Map<String, dynamic>;
      final raw = parsed['raw'] as String;
      // Decode base64url and verify it contains the filename.
      final padded = raw + '=' * ((4 - raw.length % 4) % 4);
      final decoded = utf8.decode(base64Url.decode(padded));
      expect(decoded, contains('r.pdf'));
      expect(decoded, contains('application/pdf'));
    });
  });
}
