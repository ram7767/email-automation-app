import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:email_automation/core/gmail/mime_builder.dart';

const _allowedHosts = {
  'www.googleapis.com',
  'oauth2.googleapis.com',
  'accounts.google.com',
};

const _sendUrl =
    'https://www.googleapis.com/gmail/v1/users/me/messages/send';

const _backoffSeconds = <int>[1, 2, 4, 8, 16];

class GmailException implements Exception {
  GmailException(this.message);
  final String message;
  @override
  String toString() => 'GmailException: $message';
}

class QuotaExceededException implements Exception {
  QuotaExceededException(this.message);
  final String message;
  @override
  String toString() => 'QuotaExceededException: $message';
}

class SendResult {
  const SendResult({
    required this.gmailMessageId,
    required this.gmailThreadId,
    required this.recipientHash,
  });

  final String gmailMessageId;
  final String gmailThreadId;
  final String recipientHash;
}

abstract class GmailClient {
  Future<SendResult> sendApplicationEmail({
    required String to,
    required String subject,
    required String bodyText,
    required List<EmailAttachment> attachments,
    required String profileName,
    required String categoryName,
    String? bodyHtml,
    String? sourceUrl,
  });
}

typedef SleepFn = Future<void> Function(Duration);

class HttpGmailClient implements GmailClient {
  HttpGmailClient({
    required this.auth,
    Dio? dio,
    MimeBuilder? mimeBuilder,
    SleepFn? sleep,
  })  : _dio = dio ?? Dio(),
        _mime = mimeBuilder ?? const MimeBuilder(),
        _sleep = sleep ?? Future.delayed;

  final AuthRepository auth;
  final Dio _dio;
  final MimeBuilder _mime;
  final SleepFn _sleep;

  static String hashRecipient(String email) {
    final bytes = utf8.encode(email.trim().toLowerCase());
    final digest = sha256.convert(bytes).toString();
    return digest.substring(0, 8);
  }

  void _assertHost(Uri uri) {
    if (!_allowedHosts.contains(uri.host)) {
      throw GmailException('blocked outbound to ${uri.host}');
    }
    if (uri.scheme != 'https') {
      throw GmailException('non-https URL refused');
    }
  }

  @override
  Future<SendResult> sendApplicationEmail({
    required String to,
    required String subject,
    required String bodyText,
    required List<EmailAttachment> attachments,
    required String profileName,
    required String categoryName,
    String? bodyHtml,
    String? sourceUrl,
  }) async {
    final recipientHash = hashRecipient(to);
    final mime = _mime.build(
      to: to,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      attachments: attachments,
    );
    return _send(mime: mime, recipientHash: recipientHash);
  }

  Future<SendResult> _send({
    required Uint8List mime,
    required String recipientHash,
  }) async {
    final encoded = base64Url.encode(mime);
    final body = jsonEncode({'raw': encoded});
    final uri = Uri.parse(_sendUrl);
    _assertHost(uri);

    Object? lastError;
    for (var attempt = 0; attempt <= _backoffSeconds.length; attempt++) {
      final token = await auth.currentAccessToken();
      if (token == null) {
        throw GmailException('not authenticated');
      }
      try {
        final res = await _dio.postUri<String>(
          uri,
          data: body,
          options: Options(
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
          ),
        );
        final status = res.statusCode ?? 0;
        if (status == 200) {
          final raw = res.data ?? '';
          Map<String, dynamic> data;
          try {
            data = jsonDecode(raw) as Map<String, dynamic>;
          } on Object {
            throw GmailException(
              'send: bad response body (recipient $recipientHash)',
            );
          }
          final id = data['id'] as String?;
          final threadId = data['threadId'] as String?;
          if (id == null) {
            throw GmailException(
              'send: missing message id (recipient $recipientHash)',
            );
          }
          return SendResult(
            gmailMessageId: id,
            gmailThreadId: threadId ?? id,
            recipientHash: recipientHash,
          );
        }
        if (status == 429 || status == 403 || (status >= 500 && status < 600)) {
          if (attempt >= _backoffSeconds.length) {
            throw QuotaExceededException(
              'gmail send rate-limited after ${_backoffSeconds.length} '
              'retries (recipient $recipientHash)',
            );
          }
          await _sleep(Duration(seconds: _backoffSeconds[attempt]));
          lastError = 'http $status';
          continue;
        }
        throw GmailException(
          'gmail send failed: http $status (recipient $recipientHash)',
        );
      } on DioException catch (e) {
        if (attempt >= _backoffSeconds.length) {
          throw GmailException(
            'gmail send transport failure after retries: '
            '${e.message} (recipient $recipientHash)',
          );
        }
        await _sleep(Duration(seconds: _backoffSeconds[attempt]));
        lastError = e.message;
        continue;
      }
    }
    throw QuotaExceededException(
      'gmail send exhausted retries: $lastError (recipient $recipientHash)',
    );
  }
}
