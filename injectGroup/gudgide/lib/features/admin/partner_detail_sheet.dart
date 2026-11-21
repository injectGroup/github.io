import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/partner_pipeline.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/features/admin/partner_editor_sheet.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/services/partner_service.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showPartnerDetailSheet(
  BuildContext context, {
  required PartnerClient client,
  required String partnerId,
  required bool isSuperAdmin,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => PartnerDetailSheet(
      client: client,
      partnerId: partnerId,
      isSuperAdmin: isSuperAdmin,
    ),
  );
}

/// One partner: where they are in the pipeline, what is left before they can
/// go live, who to talk to, how they connect, and the history of every change.
class PartnerDetailSheet extends StatefulWidget {
  const PartnerDetailSheet({
    super.key,
    required this.client,
    required this.partnerId,
    required this.isSuperAdmin,
  });

  final PartnerClient client;
  final String partnerId;
  final bool isSuperAdmin;

  @override
  State<PartnerDetailSheet> createState() => _PartnerDetailSheetState();
}

class _PartnerDetailSheetState extends State<PartnerDetailSheet> {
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

  /// Runs one action with the buttons disabled, then reports the outcome.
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
    final contacts = [for (final c in p.contacts) if (c.email.isNotEmpty) c.email];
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
          return const SizedBox(
            height: 160,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _body(context, matches.first);
      },
    );
  }

  Widget _body(BuildContext context, Partner p) {
    final theme = Theme.of(context);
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: Text(p.name, style: theme.textTheme.titleLarge)),
            PartnerStatusChip(
              status: p.status,
              warn: p.nextActionOverdue(DateTime.now()),
            ),
          ],
        ),
        Text(
          [
            PartnerPipeline.label(PartnerPipeline.categoryLabels, p.category),
            PartnerPipeline.label(PartnerPipeline.relationshipLabels, p.relationship),
            PartnerPipeline.label(PartnerPipeline.corridorLabels, p.corridor),
            if (p.hubs.isNotEmpty) p.hubs.join('/'),
          ].join(' · '),
          style: theme.textTheme.bodyMedium,
        ),
        if (p.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.description),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => showPartnerEditorSheet(
                      context,
                      client: widget.client,
                      isSuperAdmin: widget.isSuperAdmin,
                      partner: p,
                    ),
              icon: const AppIcon(GudgideIcon.edit),
              label: const Text('Edit details'),
            ),
            if (PartnerPipeline.canSendRequest(p.status, p.relationship) &&
                p.contacts.any((c) => c.email.isNotEmpty))
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _sendRequest(p),
                icon: const AppIcon(GudgideIcon.mail),
                label: const Text('Send partnership request'),
              ),
          ],
        ),
        if (p.lastOutreachAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Last request sent ${_date(p.lastOutreachAt)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        _heading(context, 'Status'),
        if (next.isEmpty)
          Text(
            p.status == 'ended'
                ? 'This partnership has ended. Add a new record to start again.'
                : 'No moves available.',
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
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
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'A super admin makes partners live.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (showChecklist) ...[
          _heading(context, 'Before this partner can go live'),
          for (final item in p.checklist)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: AppIcon(
                item.ok ? GudgideIcon.checkCircle : GudgideIcon.radioOff,
                color: item.ok ? theme.colorScheme.primary : null,
                forceSvg: true,
              ),
              title: Text(item.label),
            ),
        ],
        if (!PartnerPipeline.canGoLive(p.relationship))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Tracked for reference only. This kind of record can never be '
              'shown to members.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        _heading(context, 'Follow up'),
        _row('Next action', p.nextAction.isEmpty ? 'None set' : p.nextAction),
        _row('Due', _date(p.nextActionAt)),
        _row('Last contact', _date(p.lastContactedAt)),
        _heading(context, 'Contacts'),
        if (p.contacts.isEmpty) const Text('No contacts yet.'),
        for (final c in p.contacts)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(c.name.isEmpty ? c.email : c.name),
            subtitle: Text(
              [
                if (c.role.isNotEmpty) c.role,
                if (c.email.isNotEmpty) c.email,
                if (c.phone.isNotEmpty) c.phone,
              ].join(' · '),
            ),
          ),
        _heading(context, 'Links'),
        if (p.links.isEmpty) const Text('No links yet.'),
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
        _heading(context, 'Agreement and compliance'),
        _row('Agreement',
            PartnerPipeline.label(PartnerPipeline.agreementLabels, p.agreementType)),
        _row('Signed', _date(p.agreementSignedAt)),
        _row('Expires', _date(p.agreementExpiresAt)),
        if (p.commercialSummary.isNotEmpty) _row('Terms', p.commercialSummary),
        _row(
          'Regulator',
          p.regulator.isEmpty
              ? 'None recorded'
              : '${p.regulator} ${p.regulatorNumber}'.trim(),
        ),
        _row(
          'Register check',
          p.complianceVerifiedAt == null
              ? 'Not checked'
              : 'Checked ${_date(p.complianceVerifiedAt)}',
        ),
        _row('Details verified', p.dataVerified ? 'Yes' : 'No'),
        _heading(context, 'Integration'),
        _row('Mode',
            PartnerPipeline.label(PartnerPipeline.integrationModeLabels, p.integrationMode)),
        if (p.integrationMode == 'api') ...[
          _row('API status', p.apiStatus.replaceAll('_', ' ')),
          if (p.lastCheckAt != null)
            _row('Last check', '${_date(p.lastCheckAt)} · ${p.lastCheckDetail}'),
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
            style: theme.textTheme.bodySmall,
          ),
        _heading(context, 'Public listing and AI'),
        _row('Directory listing', p.publicEnabled ? 'On when active' : 'Off'),
        if (p.publicBlurb.isNotEmpty) _row('Description', p.publicBlurb),
        _row('AI may cite', p.citeDomains.isEmpty ? 'Nothing extra' : p.citeDomains.join(', ')),
        _row('May push rules', p.mayPushRules ? 'Yes' : 'No'),
        if (widget.isSuperAdmin &&
            p.relationship == 'partner' &&
            const {'agreed', 'integrating', 'active'}.contains(p.status))
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _invite(p),
              icon: const AppIcon(GudgideIcon.personAdd),
              label: const Text('Invite partner user'),
            ),
          ),
        _heading(context, 'Notes and history'),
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
        const SizedBox(height: 8),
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
                    leading: AppIcon(_activityIcon(a.type), forceSvg: true),
                    title: Text(_activityTitle(a)),
                    subtitle: a.text.isEmpty ? null : Text(a.text),
                    trailing: Text(_date(a.createdAt)),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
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

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

/// Confirmation for a status move. Pops the optional note, or null on cancel.
/// Its own widget so the note controller outlives the closing animation.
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

/// Pick a saved contact and edit the wording before a request is sent.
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
