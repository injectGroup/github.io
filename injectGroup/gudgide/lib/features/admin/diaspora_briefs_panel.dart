import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/diaspora_brief_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/app_tall_sheet.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _BriefsFilter { all, draft, approved, published }

/// Admin → Knowledge → Briefs — Knowledge Hub chrome for Lounge discussion briefs.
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
  final _composeKey = GlobalKey();

  DateTime? _scheduledFor;
  String? _editingId;
  bool _busy = false;
  bool _watching = false;
  bool _showCompose = false;
  _BriefsFilter _filter = _BriefsFilter.all;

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

  static String _whenLabel(DateTime? utc) {
    if (utc == null) return '';
    final local = utc.toLocal();
    final date = ProfileChangePolicy.formatDate(local);
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$date · $hh:$mm local';
  }

  KnowledgeStatusKind _statusKind(DiasporaBrief b) {
    if (b.isPublished) return KnowledgeStatusKind.completed;
    if (b.isApproved) return KnowledgeStatusKind.inProgress;
    if (b.isWithdrawn || b.isDismissed) return KnowledgeStatusKind.todo;
    return KnowledgeStatusKind.urgent;
  }

  String _statusLabel(DiasporaBrief b) {
    if (b.isPublished) return 'Published';
    if (b.isApproved) return 'Queued';
    if (b.isWithdrawn) return 'Withdrawn';
    if (b.isDismissed) return 'Dismissed';
    return b.isAiOrigin ? 'AI draft' : 'Draft';
  }

  String _subtitle(DiasporaBrief b) {
    final bits = <String>[];
    if (b.isAiOrigin) bits.add('AI watch');
    if (b.channelId.isNotEmpty) bits.add(b.channelId);
    final when = b.scheduledFor ?? b.proposedScheduledFor;
    if (when != null) {
      bits.add(
        b.scheduledFor != null
            ? 'Schedules ${_whenLabel(when)}'
            : 'Proposed ${_whenLabel(when)}',
      );
    } else if (b.isDraft) {
      bits.add('Needs schedule or AI slot on approve');
    }
    if (b.tags.isNotEmpty) bits.add(b.tags.take(3).join(' · '));
    if (bits.isEmpty && b.body.isNotEmpty) {
      return b.body.length > 110 ? '${b.body.substring(0, 110).trim()}…' : b.body;
    }
    return bits.join(' · ');
  }

  bool _matchesFilter(DiasporaBrief b) {
    return switch (_filter) {
      _BriefsFilter.all => !b.isDismissed && !b.isWithdrawn,
      _BriefsFilter.draft => b.isDraft,
      _BriefsFilter.approved => b.isApproved,
      _BriefsFilter.published => b.isPublished,
    };
  }

  void _loadIntoForm(DiasporaBrief brief) {
    setState(() {
      _showCompose = true;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _composeKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: 0.05,
        );
      }
    });
  }

  void _startCompose() {
    _clearForm();
    setState(() => _showCompose = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _composeKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: 0.05,
        );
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

  void _closeCompose() {
    _clearForm();
    setState(() => _showCompose = false);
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
        _scheduledFor?.toLocal() ??
            DateTime(date.year, date.month, date.day, 8),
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

  Future<void> _openDetail(DiasporaBrief brief) async {
    final scheme = Theme.of(context).colorScheme;
    // Why: drag-handle alone fails often on phone/web with a scrolling body;
    // AppSheetHeader gives an explicit Back/Close without Edit / Approve / Withdraw.
    await showAppTallSheet<void>(
      context: context,
      builder: (ctx) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(
              title: 'Lounge brief',
              subtitle: _statusLabel(brief),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            brief.title.isEmpty ? '(untitled)' : brief.title,
                            style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        KnowledgeStatusTag(
                          label: _statusLabel(brief),
                          kind: _statusKind(brief),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _subtitle(brief),
                      style: GudGideChromeText.description(ctx),
                    ),
                    if (brief.body.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        brief.body,
                        style: Theme.of(ctx).textTheme.bodyLarge,
                      ),
                    ],
                    if (brief.whyItMatters.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Why it matters',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(brief.whyItMatters),
                    ],
                    if (brief.discussionPrompt.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Discussion',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(brief.discussionPrompt),
                    ],
                    if (brief.primaryUrl.isNotEmpty ||
                        brief.citations.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Sources',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      if (brief.primaryUrl.isNotEmpty)
                        _LinkRow(url: brief.primaryUrl),
                      for (final c in brief.citations)
                        _LinkRow(url: c.url, label: c.title),
                    ],
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (brief.isDraft || brief.isApproved)
                          FilledButton.tonal(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _loadIntoForm(brief);
                            },
                            child: const Text('Edit'),
                          ),
                        if (brief.isDraft)
                          FilledButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _approve(brief.id);
                            },
                            child: Text(
                              brief.scheduledFor == null
                                  ? 'Approve (AI schedules)'
                                  : 'Approve',
                            ),
                          ),
                        if (brief.isDraft && brief.isAiOrigin)
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _dismiss(brief.id);
                            },
                            child: Text(
                              'Dismiss',
                              style: TextStyle(color: scheme.error),
                            ),
                          ),
                        if (brief.isPublished || brief.isApproved)
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _withdraw(brief.id);
                            },
                            child: Text(
                              'Withdraw',
                              style: TextStyle(color: scheme.error),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _composeCard(BuildContext context) {
    final theme = Theme.of(context);
    return KeyedSubtree(
      key: _composeKey,
      child: AppSectionCard(
        title: _editingId == null ? 'Compose draft' : 'Edit draft',
        trailing: IconButton(
          tooltip: 'Close',
          onPressed: _busy ? null : _closeCompose,
          icon: const Icon(Icons.close),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Shared for both Lounges. Pass the editorial test: UK and NG '
              'members both care. Immigration/policy tags need a source URL.',
              style: GudGideChromeText.description(context),
            ),
            const SizedBox(height: 14),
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
                labelText: 'Tags',
                hintText: 'remittance, culture — use visa/policy when needed',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _citeTitle,
                    decoration: const InputDecoration(
                      labelText: 'Source title',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _citeUrl,
                    decoration: const InputDecoration(
                      labelText: 'Source URL',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.url,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickSchedule,
              icon: const AppIcon(GudgideIcon.calendarDay, size: 18),
              label: Text(
                _scheduledFor == null
                    ? 'Set publish time (optional)'
                    : 'Publishes ${_whenLabel(_scheduledFor)}',
              ),
            ),
            const SizedBox(height: 14),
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
                  onPressed: _busy ? null : _closeCompose,
                  child: const Text('Cancel'),
                ),
              ],
            ),
            if (_editingId != null) ...[
              const SizedBox(height: 6),
              Text(
                'Editing $_editingId',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<List<DiasporaBrief>>(
      stream: _service.watchBriefs(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <DiasporaBrief>[];
        final active = all
            .where((b) => !b.isDismissed && !b.isWithdrawn)
            .toList(growable: false);
        final drafts = active.where((b) => b.isDraft).length;
        final approved = active.where((b) => b.isApproved).length;
        final published = active.where((b) => b.isPublished).length;
        final aiDrafts =
            active.where((b) => b.isDraft && b.isAiOrigin).length;
        final filtered =
            active.where(_matchesFilter).toList(growable: false);

        final urgent = drafts > 0;
        final focusTitle = drafts > 0
            ? 'Priority: review Lounge briefs'
            : approved > 0
                ? 'Briefs queued for Lounge'
                : 'Briefs board is clear';
        final focusDetail = drafts > 0
            ? '$drafts draft${drafts == 1 ? '' : 's'} waiting — '
                'approve shared diaspora openers for both Lounges.'
            : approved > 0
                ? '$approved approved brief${approved == 1 ? '' : 's'} '
                    'will publish one per day (morning or evening UTC).'
                : 'Run channel watch or compose a draft. Same body posts to UK and NG.';

        final filterLabels = [
          'All (${active.length})',
          'Drafts ($drafts)',
          'Queued ($approved)',
          'Published ($published)',
        ];

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: focusTitle,
              detail: focusDetail,
              progress: drafts == 0 && approved == 0
                  ? 1.0
                  : (published /
                          (published + drafts + approved).clamp(1, 999))
                      .clamp(0.08, 0.95),
              progressLabel: urgent
                  ? '$drafts to review · $aiDrafts from AI watch'
                  : '$published published · one per day · 08:00 / 18:00 UTC',
              urgent: urgent,
              onTap: drafts > 0
                  ? () => setState(() => _filter = _BriefsFilter.draft)
                  : null,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 3) /
                        4
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.feedback,
                      label: 'Drafts',
                      value: '$drafts',
                      detail: aiDrafts > 0
                          ? '$aiDrafts from AI watch'
                          : 'Awaiting approve',
                      accent: urgent ? scheme.error : GudGideColors.goldBright,
                      onTap: () =>
                          setState(() => _filter = _BriefsFilter.draft),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.calendarDay,
                      label: 'Queued',
                      value: '$approved',
                      detail: 'Approved to publish',
                      accent: GudGideColors.primary,
                      onTap: () =>
                          setState(() => _filter = _BriefsFilter.approved),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.checkCircle,
                      label: 'Published',
                      value: '$published',
                      detail: 'Live in Lounges',
                      accent: GudGideColors.success,
                      onTap: () =>
                          setState(() => _filter = _BriefsFilter.published),
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.chat,
                      label: 'Board',
                      value: '${active.length}',
                      detail: 'Active briefs',
                      accent: scheme.tertiary,
                      onTap: () => setState(() => _filter = _BriefsFilter.all),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            AppSectionCard(
              title: 'Channel watch',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'AI scans official, news, and social channels, then opens '
                    'drafts here for HITL — same approve pattern as Knowledge reviews.',
                    style: GudGideChromeText.description(context),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: (_watching || _busy) ? null : _watchNow,
                          icon: _watching
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.primary,
                                  ),
                                )
                              : const AppIcon(GudgideIcon.search, size: 18),
                          label: Text(
                            _watching ? 'Watching…' : 'Watch channels now',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: _busy ? null : _startCompose,
                        icon: const Icon(Icons.add),
                        label: const Text('Compose'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_showCompose) ...[
              const SizedBox(height: KnowledgeHubChrome.sectionGap),
              _composeCard(context),
            ],
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Briefs',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            KnowledgeFilterBar(
              labels: filterLabels,
              selectedIndex: _BriefsFilter.values.indexOf(_filter),
              onSelected: (i) => setState(
                () => _filter = _BriefsFilter.values[i],
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text('${snapshot.error}'),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              AppSectionCard(
                title: 'Nothing here',
                child: Text(
                  _filter == _BriefsFilter.draft
                      ? 'No drafts. Run Watch channels now or Compose.'
                      : 'No briefs in this filter. Switch to All or Compose.',
                  style: GudGideChromeText.description(context),
                ),
              )
            else
              for (final b in filtered)
                KnowledgeItemCard(
                  title: b.title.isEmpty ? '(untitled)' : b.title,
                  subtitle: _subtitle(b),
                  statusLabel: _statusLabel(b),
                  statusKind: _statusKind(b),
                  leadingComplete: b.isPublished,
                  openLabel: b.isDraft
                      ? 'Review'
                      : b.isApproved
                          ? 'Open'
                          : 'View',
                  onOpen: () => _openDetail(b),
                ),
          ],
        );
      },
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.url, this.label});

  final String url;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: () async {
          final uri = Uri.tryParse(url);
          if (uri == null) return;
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
        child: Text(
          label == null || label!.isEmpty ? url : '$label — $url',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                decoration: TextDecoration.underline,
              ),
        ),
      ),
    );
  }
}
