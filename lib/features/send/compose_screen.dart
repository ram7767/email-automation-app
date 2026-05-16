import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/gmail/providers.dart';
import 'package:email_automation/core/gmail/send_job.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_button.dart';
import 'package:email_automation/core/widgets/async_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ComposeScreen extends ConsumerWidget {
  const ComposeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncIdx = ref.watch(profileIndexStreamProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compose'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home/dashboard'),
        ),
      ),
      body: AsyncView<ProfileIndex>(
        value: asyncIdx,
        onRetry: () => ref.invalidate(profileIndexStreamProvider),
        data: (idx) => _ComposeForm(index: idx),
      ),
    );
  }
}

class _ComposeForm extends ConsumerStatefulWidget {
  const _ComposeForm({required this.index});
  final ProfileIndex index;

  @override
  ConsumerState<_ComposeForm> createState() => _ComposeFormState();
}

class _ComposeFormState extends ConsumerState<_ComposeForm> {
  final _to = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String? _profileId;
  String? _categoryId;
  String? _resumeId;
  bool _sending = false;

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Profile? get _profile {
    if (_profileId == null) return null;
    for (final p in widget.index.profiles) {
      if (p.id == _profileId) return p;
    }
    return null;
  }

  Category? get _category {
    final p = _profile;
    if (p == null || _categoryId == null) return null;
    for (final c in p.categories) {
      if (c.id == _categoryId) return c;
    }
    return null;
  }

  Resume? get _resume {
    final c = _category;
    if (c == null || _resumeId == null) return null;
    for (final r in c.resumes) {
      if (r.id == _resumeId) return r;
    }
    return null;
  }

  Future<void> _send() async {
    final to = _to.text.trim();
    final subject = _subject.text.trim();
    final body = _body.text;
    final profile = _profile;
    final category = _category;
    final resume = _resume;
    if (to.isEmpty ||
        subject.isEmpty ||
        body.isEmpty ||
        profile == null ||
        category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill all required fields.')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      final queue = ref.read(sendQueueProvider);
      await queue.hydrate();
      await queue.enqueue(
        to: to,
        subject: subject,
        bodyText: body,
        profileId: profile.id,
        profileName: profile.name,
        categoryId: category.id,
        categoryName: category.name,
        attachments: [
          if (resume != null)
            SendJobAttachmentRef(
              resumeId: resume.id,
              fileId: resume.fileId,
              filename: resume.name,
              mimeType: resume.mimeType ?? 'application/octet-stream',
            ),
        ],
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Queued — sending now')),
      );
      context.go('/home/dashboard');
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to queue: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = widget.index.profiles;
    final categories = _profile?.categories ?? const <Category>[];
    final resumes = _category?.resumes ?? const <Resume>[];

    return ListView(
      padding: const EdgeInsets.all(AppSpace.x4),
      children: [
        TextField(
          controller: _to,
          decoration: const InputDecoration(labelText: 'To', border: OutlineInputBorder()),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: AppSpace.x3),
        DropdownButtonFormField<String>(
          initialValue: _profileId,
          decoration: const InputDecoration(labelText: 'Profile', border: OutlineInputBorder()),
          items: [
            for (final p in profiles)
              DropdownMenuItem(value: p.id, child: Text(p.name)),
          ],
          onChanged: (v) => setState(() {
            _profileId = v;
            _categoryId = null;
            _resumeId = null;
          }),
        ),
        const SizedBox(height: AppSpace.x3),
        DropdownButtonFormField<String>(
          initialValue: _categoryId,
          decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
          items: [
            for (final c in categories)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: profiles.isEmpty
              ? null
              : (v) => setState(() {
                    _categoryId = v;
                    _resumeId = _category?.defaultResumeId;
                  }),
        ),
        const SizedBox(height: AppSpace.x3),
        DropdownButtonFormField<String>(
          initialValue: _resumeId,
          decoration: const InputDecoration(labelText: 'Resume', border: OutlineInputBorder()),
          items: [
            for (final r in resumes)
              DropdownMenuItem(value: r.id, child: Text(r.name)),
          ],
          onChanged: resumes.isEmpty
              ? null
              : (v) => setState(() => _resumeId = v),
        ),
        const SizedBox(height: AppSpace.x3),
        TextField(
          controller: _subject,
          decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
        ),
        const SizedBox(height: AppSpace.x3),
        TextField(
          controller: _body,
          maxLines: 10,
          minLines: 6,
          decoration: const InputDecoration(labelText: 'Body', border: OutlineInputBorder()),
        ),
        const SizedBox(height: AppSpace.x6),
        AppButton(
          label: _sending ? 'Queuing...' : 'Send',
          loading: _sending,
          onPressed: _sending ? null : _send,
        ),
      ],
    );
  }
}
