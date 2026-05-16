import 'dart:convert';
import 'dart:typed_data';

import 'package:email_automation/core/gmail/email_attachment.dart';
import 'package:enough_mail/enough_mail.dart';

class MimeBuilder {
  const MimeBuilder({this.from});

  final String? from;

  Uint8List build({
    required String to,
    required String subject,
    required String bodyText,
    required List<EmailAttachment> attachments,
    String? bodyHtml,
  }) {
    final wrapper = MessageBuilder()
      ..setContentType(MediaType.fromText('multipart/mixed'))
      ..subject = subject
      ..to = [MailAddress(null, to)];
    if (from != null) {
      wrapper.from = [MailAddress(null, from!)];
    }

    final alternative = MessageBuilder()
      ..setContentType(MediaType.fromText('multipart/alternative'))
      ..addTextPlain(
        bodyText,
        transferEncoding: TransferEncoding.eightBit,
      )
      ..addTextHtml(
        bodyHtml ?? _bodyTextToHtml(bodyText),
        transferEncoding: TransferEncoding.eightBit,
      );
    wrapper.addPart(mimePart: alternative.buildMimeMessage());

    for (final att in attachments) {
      wrapper.addBinary(
        att.bytes,
        MediaType.fromText(att.mimeType),
        filename: att.filename,
      );
    }

    final mime = wrapper.buildMimeMessage();
    final rendered = _ensureCrlf(mime.renderMessage());
    return Uint8List.fromList(utf8.encode(rendered));
  }

  String _ensureCrlf(String text) {
    final unified = text.replaceAll('\r\n', '\n');
    return unified.replaceAll('\n', '\r\n');
  }

  String _bodyTextToHtml(String text) {
    final escaped = const HtmlEscape().convert(text);
    return '<html><body><pre style="font-family:inherit;white-space:pre-wrap;">'
        '$escaped</pre></body></html>';
  }
}

Uint8List buildMime({
  required String to,
  required String subject,
  required String bodyText,
  required List<EmailAttachment> attachments,
  String? bodyHtml,
  String? from,
}) =>
    MimeBuilder(from: from).build(
      to: to,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      attachments: attachments,
    );
