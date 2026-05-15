import 'package:email_automation/core/drive/sent_entry.dart';

SentEntry sentEntry({
  String id = '00000000-0000-0000-0000-000000000001',
  String? sentAt,
  String profileName = 'Flutter',
  String categoryName = 'Senior',
  String recipientHash = 'abcd1234',
  String subject = 'Application',
  String gmailMessageId = 'gm_1',
  String? gmailThreadId,
  SentClient client = SentClient.flutterApp,
  String? resumeName,
  String? sourceUrl,
}) =>
    SentEntry(
      id: id,
      sentAt: sentAt ?? '2026-05-15T12:00:00.000Z',
      profileName: profileName,
      categoryName: categoryName,
      recipientHash: recipientHash,
      subject: subject,
      gmailMessageId: gmailMessageId,
      gmailThreadId: gmailThreadId,
      client: client,
      resumeName: resumeName,
      sourceUrl: sourceUrl,
    );

Map<String, dynamic> sentLogJson({
  String shard = 'sent_emails_2026-05.json',
  List<SentEntry> entries = const [],
}) =>
    <String, dynamic>{
      'schemaVersion': 1,
      'currentShard': shard,
      'entries': entries.map((e) => e.toJson()).toList(),
    };
