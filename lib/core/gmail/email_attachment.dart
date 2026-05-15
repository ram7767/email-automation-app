import 'dart:typed_data';

class EmailAttachment {
  const EmailAttachment({
    required this.filename,
    required this.mimeType,
    required this.bytes,
    this.resumeId,
  });

  final String filename;
  final String mimeType;
  final Uint8List bytes;
  final String? resumeId;
}
