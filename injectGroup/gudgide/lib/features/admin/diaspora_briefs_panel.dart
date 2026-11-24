import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/diaspora_brief_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin → Knowledge → Briefs: AI drafts + compose, approve, withdraw Lounge posts.
class DiasporaBriefsPanel extends StatefulWidget {
  const DiasporaBriefsPanel({super.key, required this.session, this.service});

  final SessionState session;
  final DiasporaBriefService? service;

  @override
  State<DiasporaBriefsPanel> createState() => _DiasporaBriefsPanelState();
}

class _DiasporaBriefsPanelState extends State<DiasporaBriefsPanel> {
  late final DiasporaBriefService _service =
      widget.service ?? DiasporaBriefService();

  final _title = TextEditingController();
  final _body = TextEditingController();
  final _why = TextEditingController();
  final _prompt = TextEditingController();
  final _tags = TextEditingController();
  final _citeTitle = TextEditingController();
  final _citeUrl = TextEditingController();
  DateTime? _scheduledFor;
  String? _editingId;
  bool _busy = false;
  bool _watching = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _why.dispose();
    _prompt.dispose();
    _tags.dispose();
    _citeTitle.dispose();
    _citeUrl.dispose();
    super.dispose();
  }

  List<String> _parseTags(String raw) => raw
      .split(RegExp(r'[,#\s]+'))
      .map((t) => t.trim().toLowerCase())
      .where((t) => t.isNotEmpty)
      .toList();

  void _loadIntoForm(DiasporaBrief brief) {
    setState(() {
      _editingId = brief.id;
      _title.text = brief.title;
      _body.text = brief.body;
      _why.text = brief.whyItMatters;
      _prompt.text = brief.discussionPrompt;
      _tags.text = brief.tags.join(', ');
      _scheduledFor = brief.scheduledFor?.toUtc();
      if (brief.citations.isNotEmpty) {
        _citeTitle.text = brief.citations.first.title;
        _citeUrl.text = brief.citations.first.url;
      } else {
        _citeTitle.clear();
        _citeUrl.clear();
      }
    });
  }

  void _clearForm() {
    setState(() {
      _editingId = null;
      _title.clear();
      _body.clear();
      _why.clear();
      _prompt.clear();
      _tags.clear();
      _citeTitle.clear();
      _citeUrl.clear();
      _scheduledFor = null;
    });
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now().toUtc();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledFor?.toLocal() ?? now.toLocal(),
      firstDate: now.toLocal().subtract(const Duration(days: 1)),
      lastDate: now.toLocal().add(const Duration(days: 90)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _scheduledFor?.toLocal() ?? DateTime(date.year, date.month, date.day, 8),
      ),
    );
    if (time == null || !mounted) return;
    final local = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() => _scheduledFor = local.toUtc());
  }

  Future<void> _saveDraft() async {
    if (_busy) return;
    setState(() => _busy = true);
    final citations = <DiasporaBriefCitation>[];
    final url = _citeUrl.text.trim();
    if (url.isNotEmpty) {
      citations.add(
        DiasporaBriefCitation(
          title: _citeTitle.text.trim().isEmpty
              ? 'Source'
              : _citeTitle.text.trim(),
          url: url,
        ),
      );
    }
    final result = await _service.upsert(
      contentId: _editingId,
      title: _title.text.trim(),
      body: _body.text.trim(),
      whyItMatters: _why.text.trim(),
      discussionPrompt: _prompt.text.trim(),
      tags: _parseTags(_tags.text),
      citations: citations,
      scheduledFor: _scheduledFor,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.ok && result.contentId != null) {
        _editingId = result.contentId;
      }
    });
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? (result.ok ? 'Saved' : 'Failed'))),
    );
  }

  Future<void> _approve(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await _service.approve(id);
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? '')),
    );
  }

  Future<void> _dismiss(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await _service.dismiss(id);
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? '')),
    );
  }

  Future<void> _watchNow() async {
    if (_watching || _busy) return;
    setState(() => _watching = true);
    final result = await _service.watchNow();
    if (!mounted) return;
    setState(() => _watching = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? '')),
    );
  }

  Future<void> _withdraw(String id) async {
    if (_busy) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Withdraw brief?'),
        content: const Text(
          'Both UK and NG Lounge copies will be hidden. Members will no longer see them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    final result = await _service.withdraw(id);
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message ?? '')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        AppSectionIntro(
          title: 'Diaspora Lounge briefs',
          hideAfterFirstOpen: false,
          storageKey: 'admin_diaspora_briefs',
          child: Text(
            'The AI watches news and social channels daily, drafts briefs here, '
            'and after you approve it schedules the next Mon/Wed/Fri 08:00 UTC '
            'slot (unless you set a time). Pass the editorial test (UK and NG '
            'members both care). No Profile inbox notify on publish.',
          ),
        ),
        const SizedBox(height: 12),
        AppSectionCard(
          title: 'AI channel watch',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Finds updates across official, news, and social channels, '
                'then opens drafts for review — same HITL pattern as Knowledge reviews.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: (_watching || _busy) ? null : _watchNow,
                icon: _watching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.travel_explore),
                label: Text(_watching ? 'Watching…' : 'Watch channels now'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSectionCard(
          title: _editingId == null ? 'Compose draft' : 'Edit draft',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Headline',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _body,
                decoration: const InputDecoration(
                  labelText: 'Summary (2–4 sentences)',
                  border: OutlineInputBorder(),
                ),
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _why,
                decoration: const InputDecoration(
                  labelText: 'Why it matters for people abroad',
                  border: OutlineInputBorder(),
                ),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _prompt,
                decoration: const InputDecoration(
                  labelText: 'Discussion question',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tags,
                decoration: const InputDecoration(
                  labelText: 'Tags (comma-separated)',
                  hintText: 'remittance, culture — use visa/policy when needed',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _citeTitle,
                decoration: const InputDecoration(
                  labelText: 'Source title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _citeUrl,
                decoration: const InputDecoration(
                  labelText: 'Source URL (required for immigration/policy)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickSchedule,
                icon: const Icon(Icons.schedule),
                label: Text(
                  _scheduledFor == null
                      ? 'Set schedule (UTC)'
                      : 'Scheduled ${_scheduledFor!.toUtc().toIso8601String()}',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _saveDraft,
                      child: Text(_busy ? 'Saving…' : 'Save draft'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _busy ? null : _clearForm,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Recent briefs', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<List<DiasporaBrief>>(
          stream: _service.watchBriefs(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Could not load briefs: ${snapshot.error}',
                style: theme.textTheme.bodyMedium,
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final briefs = snapshot.data!
                .where((b) => !b.isDismissed)
                .toList(growable: false);
            if (briefs.isEmpty) {
              return Text(
                'No briefs yet. Run Watch channels now or compose a draft.',
                style: theme.textTheme.bodyMedium,
              );
            }
            return Column(
              children: [
                for (final b in briefs)
                  AppSectionCard(
                    title: b.title.isEmpty ? '(untitled)' : b.title,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          [
                            b.status.toUpperCase(),
                            if (b.isAiOrigin) 'AI',
                            if (b.channelId.isNotEmpty) b.channelId,
                            if (b.scheduledFor != null)
                              b.scheduledFor!.toUtc().toIso8601String()
                            else if (b.proposedScheduledFor != null)
                              'proposed ${b.proposedScheduledFor!.toUtc().toIso8601String()}',
                          ].join(' · '),
                          style: theme.textTheme.labelLarge,
                        ),
                        if (b.body.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            b.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (b.primaryUrl.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            b.primaryUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (b.isDraft || b.isApproved)
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _loadIntoForm(b),
                                child: const Text('Edit'),
                              ),
                            if (b.isDraft)
                              FilledButton(
                                onPressed: _busy
                                    ? null
                                    : () => _approve(b.id),
                                child: Text(
                                  b.scheduledFor == null
                                      ? 'Approve (AI schedules)'
                                      : 'Approve',
                                ),
                              ),
                            if (b.isDraft && b.isAiOrigin)
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _dismiss(b.id),
                                child: const Text('Dismiss'),
                              ),
                            if (b.isPublished || b.isApproved)
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _withdraw(b.id),
                                child: const Text('Withdraw'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
