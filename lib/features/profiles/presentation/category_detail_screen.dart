import 'dart:async';
import 'dart:typed_data';

import 'package:email_automation/core/drive/profile_index.dart';
import 'package:email_automation/core/drive/providers.dart';
import 'package:email_automation/core/theme/tokens.dart';
import 'package:email_automation/core/widgets/app_card.dart';
import 'package:email_automation/core/widgets/async_view.dart';
import 'package:email_automation/features/profiles/notifiers/profiles_notifier.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

typedef ResumePicker = Future<PickedResume?> Function();

@immutable
class PickedResume {
  const PickedResume({required this.bytes, required this.name, required this.mimeType});
  final Uint8List bytes;
  final String name;
  final String mimeType;
}

Future<PickedResume?> _defaultPickResume() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'doc', 'docx'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final f = result.files.first;
  final bytes = f.bytes;
  if (bytes == null) return null;
  final ext = (f.extension ?? 'pdf').toLowerCase();
  final mime = switch (ext) {
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    _ => 'application/octet-stream',
  };
  return PickedResume(bytes: bytes, name: f.name, mimeType: mime);
}

class CategoryDetailScreen extends ConsumerWidget {
  const CategoryDetailScreen({
    required this.profileId,
    required this.categoryId,
    this.pickResume,
    super.key,
  });

  final String profileId;
  final String categoryId;
  final ResumePicker? pickResume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncIdx = ref.watch(profileIndexStreamProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Category'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home/profiles/$profileId'),
          tooltip: 'Back to categories',
        ),
      ),
      body: AsyncView<ProfileIndex>(
        value: asyncIdx,
        onRetry: () => ref.invalidate(profileIndexStreamProvider),
        data: (idx) {
          final c = _findCategory(idx);
          if (c == null) {
            return const Center(child: Text('Category no longer exists.'));
          }
          return _CategoryBody(
            profileId: profileId,
            category: c,
            pickResume: pickResume ?? _defaultPickResume,
          );
        },
      ),
    );
  }

  Category? _findCategory(ProfileIndex idx) {
    for (final p in idx.profiles) {
      for (final c in p.categories) {
        if (c.id == categoryId) return c;
      }
    }
    return null;
  }
}

class _CategoryBody extends ConsumerWidget {
  const _CategoryBody({
    required this.profileId,
    required this.category,
    required this.pickResume,
  });
  final String profileId;
  final Category category;
  final ResumePicker pickResume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.x4),
      children: [
        Text(category.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: AppSpace.x6),
        _ResumesSection(category: category, pickResume: pickResume),
        const SizedBox(height: AppSpace.x6),
        _MarkdownSection(
          key: ValueKey('desc-${category.id}'),
          title: 'Description',
          initial: '',
          onSave: (body) => ref
              .read(profilesNotifierProvider.notifier)
              .updateDescription(categoryId: category.id, body: body),
        ),
        const SizedBox(height: AppSpace.x6),
        _MarkdownSection(
          key: ValueKey('tpl-${category.id}'),
          title: 'Email template',
          initial: '',
          subjectExtractor: extractSubject,
          onSave: (body) => ref
              .read(profilesNotifierProvider.notifier)
              .updateTemplate(categoryId: category.id, body: body),
        ),
      ],
    );
  }
}

String? extractSubject(String body) {
  final lines = body.split(RegExp(r'\r?\n'));
  if (lines.isEmpty || !lines.first.startsWith('---')) return null;
  for (var i = 1; i < lines.length; i++) {
    final line = lines[i];
    if (line.startsWith('---')) break;
    final m = RegExp(r'^subject:\s*(.+)$', caseSensitive: false).firstMatch(line);
    if (m != null) return m.group(1)!.trim();
  }
  return null;
}

class _ResumesSection extends ConsumerWidget {
  const _ResumesSection({required this.category, required this.pickResume});
  final Category category;
  final ResumePicker pickResume;

  Future<void> _upload(BuildContext context, WidgetRef ref) async {
    final picked = await pickResume();
    if (picked == null) return;
    try {
      await ref.read(profilesNotifierProvider.notifier).uploadResume(
            categoryId: category.id,
            bytes: picked.bytes,
            filename: picked.name,
            mimeType: picked.mimeType,
          );
    } on Object catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Resumes', style: Theme.of(context).textTheme.titleLarge),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _upload(context, ref),
                icon: const Icon(Icons.upload_file),
                label: const Text('Upload'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          if (category.resumes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.x4),
              child: Text(
                'No resumes uploaded yet.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.textMuted),
              ),
            )
          else
            for (final r in category.resumes)
              _ResumeRow(category: category, resume: r),
        ],
      ),
    );
  }
}

class _ResumeRow extends ConsumerWidget {
  const _ResumeRow({required this.category, required this.resume});
  final Category category;
  final Resume resume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDefault = category.defaultResumeId == resume.id;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.x1),
      child: Row(
        children: [
          const Icon(Icons.description_outlined),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(resume.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  '${(resume.sizeBytes / 1024).toStringAsFixed(1)} KB',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Tooltip(
            message: isDefault ? 'Default resume' : 'Set as default',
            child: IconButton(
              icon: Icon(isDefault ? Icons.star : Icons.star_border),
              onPressed: isDefault
                  ? null
                  : () => ref
                      .read(profilesNotifierProvider.notifier)
                      .setDefaultResume(categoryId: category.id, resumeId: resume.id),
            ),
          ),
          IconButton(
            tooltip: 'Delete resume',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => ref
                .read(profilesNotifierProvider.notifier)
                .deleteResume(categoryId: category.id, resumeId: resume.id),
          ),
        ],
      ),
    );
  }
}

class _MarkdownSection extends StatefulWidget {
  const _MarkdownSection({
    required this.title,
    required this.initial,
    required this.onSave,
    this.subjectExtractor,
    super.key,
  });

  final String title;
  final String initial;
  final Future<void> Function(String body) onSave;
  final String? Function(String body)? subjectExtractor;

  @override
  State<_MarkdownSection> createState() => _MarkdownSectionState();
}

class _MarkdownSectionState extends State<_MarkdownSection> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);
  Timer? _debounce;
  bool _saving = false;
  String? _subject;

  @override
  void initState() {
    super.initState();
    _subject = widget.subjectExtractor?.call(_ctrl.text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() => _subject = widget.subjectExtractor?.call(v));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(_ctrl.text);
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
              if (_saving)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_subject != null) ...[
            const SizedBox(height: AppSpace.x2),
            Text(
              'Subject: ${_subject!}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: AppSpace.x3),
          TextField(
            controller: _ctrl,
            maxLines: 8,
            minLines: 4,
            onChanged: _onChanged,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ],
      ),
    );
  }
}
