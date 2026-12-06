import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/partner_pipeline.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/partner_editor_screen.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/services/partner_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-screen partner CRM dossier — pipeline, checklist, contacts, history.
///
/// Why: Partner records are too dense for a bottom sheet; match Customer /
/// Staff profile push screens so staff can work the full record comfortably.
class PartnerDetailScreen extends StatefulWidget {
  const PartnerDetailScreen({
    super.key,
    required this.client,
    required this.partnerId,
    required this.isSuperAdmin,
  });

  final PartnerClient client;
  final String partnerId;
  final bool isSuperAdmin;

  static Future<void> open(
    BuildContext context, {
    required PartnerClient client,
    required String partnerId,
    required bool isSuperAdmin,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PartnerDetailScreen(
          client: client,
          partnerId: partnerId,
          isSuperAdmin: isSuperAdmin,
        ),
      ),
    );
  }

  @override
  State<PartnerDetailScreen> createState() => _PartnerDetailScreenState();
}

class _PartnerDetailScreenState extends State<PartnerDetailScreen> {
  late final Stream<List<Partner>> _partners = widget.client.watchPartners();
  late final Stream<List<PartnerActivity>> _activity =
      widget.client.watchActivity(widget.partnerId);
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  static String _date(DateTime? d) =>
      d == null ? 'n/a' : ProfileChangePolicy.formatDate(d);

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _notice(String text) {
    TopNoticeMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _failed(String title, String? message) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message ?? 'Try again.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _run(
    String failureTitle,
    Future<PartnerActionResult> Function() action, {
    String? success,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.ok) {
      if (success != null) _notice(success);
    } else {
      await _failed(failureTitle, result.message);
    }
  }

  Future<void> _move(Partner p, String to) async {
    final label = PartnerPipeline.label(PartnerPipeline.statusLabels, to);
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _MoveDialog(partnerName: p.name, to: to, label: label),
    );
    if (note == null || !mounted) return;
    await _run(
      'Could not move to $label',
      () => widget.client.setStatus(p.id, to, note: note),
      success: '${p.name} is now $label.',
    );
  }

  Future<void> _sendRequest(Partner p) async {
    final preview = await widget.client.sendRequest(p.id, preview: true);
    if (!mounted) return;
    if (!preview.ok) {
      await _failed('Cannot send a request', preview.message);
      return;
    }
    final contacts = [
      for (final c in p.contacts)
        if (c.email.isNotEmpty) c.email,
    ];
    final draft = await showDialog<_RequestDraft>(
      context: context,
      builder: (_) => _RequestDialog(
        contacts: contacts,
        initialMessage:
            (preview.data['preview'] as Map?)?['message']?.toString() ?? '',
      ),
    );
    if (draft == null || !mounted) return;
    await _run(
      'Request not sent',
      () => widget.client.sendRequest(
        p.id,
        contactEmail: draft.to,
        message: draft.message,
      ),
      success: 'Request sent to ${draft.to}.',
    );
  }

  Future<void> _invite(Partner p) async {
    final address = await showDialog<String>(
      context: context,
      builder: (_) => const _InviteDialog(),
    );
    if (address == null || address.isEmpty || !mounted) return;
    await _run(
      'Invite not sent',
      () => widget.client.inviteUser(p.id, address),
      success: 'Invited $address.',
    );
  }

  Future<void> _addNote(Partner p) async {
    final text = _note.text.trim();
    if (text.isEmpty) return;
    await _run('Note not saved', () => widget.client.addNote(p.id, text));
    if (mounted) _note.clear();
  }

  Future<void> _testConnection(Partner p) => _run(
        'Connection check failed',
        () async {
          final result = await widget.client.testConnection(p.id);
          if (result.ok) {
            _notice('${result.data['apiStatus']}: ${result.data['detail']}');
          }
          return result;
        },
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Partner>>(
      stream: _partners,
      builder: (context, snapshot) {
        final matches = [
          for (final p in snapshot.data ?? const <Partner>[])
            if (p.id == widget.partnerId) p,
        ];
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Partner')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        return _scaffold(context, matches.first);
      },
    );
  }

  Widget _scaffold(BuildContext context, Partner p) {
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          TextButton.icon(
            onPressed: _busy
                ? null
                : () => PartnerEditorScreen.open(
                      context,
                      client: widget.client,
                      isSuperAdmin: widget.isSuperAdmin,
                      partner: p,
                    ),
            icon: const AppIcon(GudgideIcon.edit, size: 18),
            label: const Text('Edit'),
          ),
        ],
      ),
      body: _body(context, p),
    );
  }

  Widget _body(BuildContext context, Partner p) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final next = PartnerPipeline.nextStatuses(
      p.status,
      isSuperAdmin: widget.isSuperAdmin,
    );
    final waitingForSuper = !widget.isSuperAdmin &&
        PartnerPipeline.canGoLive(p.relationship) &&
        const {'agreed', 'integrating', 'paused'}.contains(p.status);
    final showChecklist = PartnerPipeline.canGoLive(p.relationship) &&
        !const {'active', 'ended', 'declined'}.contains(p.status) &&
        p.checklist.isNotEmpty;
    final canRequest = PartnerPipeline.canSendRequest(p.status, p.relationship) &&
        p.contacts.any((c) => c.email.isNotEmpty);
    final canInvite = widget.isSuperAdmin &&
        p.relationship == 'partner' &&
        const {'agreed', 'integrating', 'active'}.contains(p.status);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _PartnerHero(
          partner: p,
          busy: _busy,
          canRequest: canRequest,
          onRequest: () => _sendRequest(p),
        ),
        const SizedBox(height: 16),
        AppSectionCard(
          title: 'Status',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (next.isEmpty)
                Text(
                  p.status == 'ended'
                      ? 'This partnership has ended. Add a new record to start again.'
                      : 'No moves available.',
                  style: theme.textTheme.bodyMedium,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final to in next)
                      (to == 'active' ? FilledButton.new : OutlinedButton.new)(
                        onPressed: _busy ? null : () => _move(p, to),
                        child: Text(_moveLabel(p.status, to)),
                      ),
                  ],
                ),
              if (waitingForSuper)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'A super admin makes partners live.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (!PartnerPipeline.canGoLive(p.relationship))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Tracked for reference only. This kind of record can never '
                    'be shown to members.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (showChecklist)
          AppSectionCard(
            title: 'Before this partner can go live',
            child: Column(
              children: [
                for (final item in p.checklist)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: AppIcon(
                      item.ok
                          ? GudgideIcon.checkCircle
                          : GudgideIcon.radioOff,
                      color: item.ok ? scheme.primary : null,
                      forceSvg: true,
                    ),
                    title: Text(item.label),
                  ),
              ],
            ),
          ),
        AppSectionCard(
          title: 'Follow up',
          child: Column(
            children: [
              _InfoRow('Next action', p.nextAction.isEmpty ? 'None set' : p.nextAction),
              _InfoRow('Due', _date(p.nextActionAt)),
              _InfoRow('Last contact', _date(p.lastContactedAt)),
              if (p.lastOutreachAt != null)
                _InfoRow('Last request', _date(p.lastOutreachAt)),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Contacts',
          child: p.contacts.isEmpty
              ? const Text('No contacts yet.')
              : Column(
                  children: [
                    for (final c in p.contacts)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: scheme.secondaryContainer,
                          child: AppIcon(
                            GudgideIcon.groups,
                            size: 18,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        title: Text(c.name.isEmpty ? c.email : c.name),
                        subtitle: Text(
                          [
                            if (c.role.isNotEmpty) c.role,
                            if (c.email.isNotEmpty) c.email,
                            if (c.phone.isNotEmpty) c.phone,
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
        ),
        AppSectionCard(
          title: 'Links',
          child: p.links.isEmpty
              ? const Text('No links yet.')
              : Column(
                  children: [
                    for (final l in p.links)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l.label.isEmpty ? l.url : l.label),
                        subtitle: Text(
                          '${PartnerPipeline.label(PartnerPipeline.linkKindLabels, l.kind)} · ${l.url}',
                        ),
                        trailing: TextButton(
                          onPressed: () => _open(l.url),
                          child: const Text('Open'),
                        ),
                      ),
                  ],
                ),
        ),
        AppSectionCard(
          title: 'Agreement and compliance',
          child: Column(
            children: [
              _InfoRow(
                'Agreement',
                PartnerPipeline.label(
                  PartnerPipeline.agreementLabels,
                  p.agreementType,
                ),
              ),
              _InfoRow('Signed', _date(p.agreementSignedAt)),
              _InfoRow('Expires', _date(p.agreementExpiresAt)),
              if (p.commercialSummary.isNotEmpty)
                _InfoRow('Terms', p.commercialSummary),
              _InfoRow(
                'Regulator',
                p.regulator.isEmpty
                    ? 'None recorded'
                    : '${p.regulator} ${p.regulatorNumber}'.trim(),
              ),
              _InfoRow(
                'Register check',
                p.complianceVerifiedAt == null
                    ? 'Not checked'
                    : 'Checked ${_date(p.complianceVerifiedAt)}',
              ),
              _InfoRow('Details verified', p.dataVerified ? 'Yes' : 'No'),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Integration',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _InfoRow(
                'Mode',
                PartnerPipeline.label(
                  PartnerPipeline.integrationModeLabels,
                  p.integrationMode,
                ),
              ),
              if (p.integrationMode == 'api') ...[
                _InfoRow('API status', p.apiStatus.replaceAll('_', ' ')),
                if (p.lastCheckAt != null)
                  _InfoRow(
                    'Last check',
                    '${_date(p.lastCheckAt)} · ${p.lastCheckDetail}',
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _testConnection(p),
                    icon: const AppIcon(GudgideIcon.networkCheck),
                    label: const Text('Test connection'),
                  ),
                ),
              ],
              if (p.integrationMode == 'webhook')
                Text(
                  'The partner posts signed rule updates to the partnerWebhook '
                  'function (see docs/design/partners.md for the signing steps).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Public listing and AI',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _InfoRow(
                'Directory listing',
                p.publicEnabled ? 'On when active' : 'Off',
              ),
              if (p.publicBlurb.isNotEmpty) _InfoRow('Description', p.publicBlurb),
              _InfoRow(
                'AI may cite',
                p.citeDomains.isEmpty ? 'Nothing extra' : p.citeDomains.join(', '),
              ),
              _InfoRow('May push rules', p.mayPushRules ? 'Yes' : 'No'),
              if (canInvite) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _invite(p),
                    icon: const AppIcon(GudgideIcon.personAdd),
                    label: const Text('Invite partner user'),
                  ),
                ),
              ],
            ],
          ),
        ),
        AppSectionCard(
          title: 'Notes and history',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Add a note',
                  suffixIcon: IconButton(
                    tooltip: 'Save note',
                    onPressed: _busy ? null : () => _addNote(p),
                    icon: const AppIcon(GudgideIcon.send, forceSvg: true),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<PartnerActivity>>(
                stream: _activity,
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <PartnerActivity>[];
                  if (items.isEmpty) return const Text('No history yet.');
                  return Column(
                    children: [
                      for (final a in items)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: AppIcon(
                              _activityIcon(a.type),
                              size: 18,
                              forceSvg: true,
                            ),
                          ),
                          title: Text(_activityTitle(a)),
                          subtitle: a.text.isEmpty ? null : Text(a.text),
                          trailing: Text(
                            _date(a.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _moveLabel(String from, String to) {
    if (to == 'prospect' && from == 'declined') return 'Reopen';
    if (to == 'agreed' && from == 'integrating') return 'Back to agreed';
    if (to == 'active' && from == 'paused') return 'Resume';
    return PartnerPipeline.label(PartnerPipeline.statusLabels, to);
  }

  static GudgideIcon _activityIcon(String type) => switch (type) {
        'note' => GudgideIcon.note,
        'status_change' => GudgideIcon.swap,
        'outreach' => GudgideIcon.mail,
        'api_check' => GudgideIcon.networkCheck,
        'invited' => GudgideIcon.personAdd,
        'created' => GudgideIcon.add,
        _ => GudgideIcon.edit,
      };

  static String _activityTitle(PartnerActivity a) => switch (a.type) {
        'note' => 'Note',
        'status_change' =>
          '${PartnerPipeline.label(PartnerPipeline.statusLabels, a.from)} → '
              '${PartnerPipeline.label(PartnerPipeline.statusLabels, a.to)}',
        'outreach' => 'Request sent',
        'api_check' => 'Connection check',
        'invited' => 'User invited',
        'created' => 'Added',
        _ => 'Edited',
      };
}

class _PartnerHero extends StatelessWidget {
  const _PartnerHero({
    required this.partner,
    required this.busy,
    required this.canRequest,
    required this.onRequest,
  });

  final Partner partner;
  final bool busy;
  final bool canRequest;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final meta = [
      PartnerPipeline.label(PartnerPipeline.categoryLabels, partner.category),
      PartnerPipeline.label(
        PartnerPipeline.relationshipLabels,
        partner.relationship,
      ),
      PartnerPipeline.label(PartnerPipeline.corridorLabels, partner.corridor),
      if (partner.hubs.isNotEmpty) partner.hubs.join('/'),
    ].join(' · ');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Why: cream wash on dark cards made light onSurface copy nearly vanish —
    // keep a light hero in dark mode and re-pair text tokens to match.
    return GudGideTheme.forceLightSurface(
      context: context,
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          return Material(
            color: scheme.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    GudGideColors.accentCream.withValues(
                      alpha: isDark ? 0.9 : 0.55,
                    ),
                    scheme.surfaceContainerLow,
                    GudGideColors.tertiaryContainerLight.withValues(
                      alpha: isDark ? 0.65 : 0.35,
                    ),
                  ],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Partner overview',
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              partner.name,
                              style: textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (partner.legalName.isNotEmpty &&
                                partner.legalName != partner.name) ...[
                              const SizedBox(height: 2),
                              Text(
                                partner.legalName,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              meta,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: scheme.primaryContainer,
                        child: AppIcon(
                          GudgideIcon.handshake,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PartnerStatusChip(
                        status: partner.status,
                        warn: partner.nextActionOverdue(DateTime.now()),
                      ),
                      if (partner.dataVerified)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: GudGideColors.tertiaryContainerLight,
                          avatar: AppIcon(
                            GudgideIcon.checkCircle,
                            size: 16,
                            color: GudGideColors.tertiary,
                            forceSvg: true,
                          ),
                          label: const Text('Verified'),
                        ),
                      if (partner.publicEnabled)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: scheme.secondaryContainer,
                          label: const Text('Directory when live'),
                        ),
                    ],
                  ),
                  if (partner.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      partner.description,
                      style: textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ],
                  if (canRequest) ...[
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        onPressed: busy ? null : onRequest,
                        icon: const AppIcon(GudgideIcon.mail),
                        label: const Text('Send partnership request'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

/// Confirmation for a status move. Pops the optional note, or null on cancel.
class _MoveDialog extends StatefulWidget {
  const _MoveDialog({
    required this.partnerName,
    required this.to,
    required this.label,
  });

  final String partnerName;
  final String to;
  final String label;

  @override
  State<_MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<_MoveDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warning = switch (widget.to) {
      'active' =>
        'This publishes the partner to members (if a public listing is on) '
            'and lets the AI cite their websites.',
      'paused' || 'ended' =>
        'This removes the partner from the directory and stops the AI using '
            'their rules and websites.',
      _ => null,
    };
    return AlertDialog(
      title: Text('Move ${widget.partnerName} to ${widget.label}?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (warning != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(warning),
            ),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            maxLines: 2,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_note.text),
          child: Text('Move to ${widget.label}'),
        ),
      ],
    );
  }
}

typedef _RequestDraft = ({String to, String message});

class _RequestDialog extends StatefulWidget {
  const _RequestDialog({required this.contacts, required this.initialMessage});

  final List<String> contacts;
  final String initialMessage;

  @override
  State<_RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<_RequestDialog> {
  late final _message = TextEditingController(text: widget.initialMessage);
  late String _to = widget.contacts.first;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Send partnership request'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _to,
              decoration: const InputDecoration(labelText: 'To'),
              items: [
                for (final e in widget.contacts)
                  DropdownMenuItem(value: e, child: Text(e)),
              ],
              onChanged: (v) => setState(() => _to = v ?? _to),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Message',
                helperText:
                    'Sent in the gudgide email design. One request per '
                    'partner every 7 days.',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop((to: _to, message: _message.text)),
          child: const Text('Send'),
        ),
      ],
    );
  }
}

class _InviteDialog extends StatefulWidget {
  const _InviteDialog();

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invite a partner user'),
      content: TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        decoration: const InputDecoration(
          labelText: 'Their work email',
          helperText:
              'They sign up with this email, verify it, and can then push '
              'rules for this partner only.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_email.text.trim()),
          child: const Text('Invite'),
        ),
      ],
    );
  }
}
