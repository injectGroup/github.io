import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/rights_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin Safety → Rights queue for open accountRightsRequests.
class RightsRequestsPanel extends StatelessWidget {
  const RightsRequestsPanel({super.key, this.firestore});

  final FirebaseFirestore? firestore;

  Stream<QuerySnapshot<Map<String, dynamic>>> _watch() {
    final db = firestore ?? FirebaseFirestore.instance;
    return db
        .collection('accountRightsRequests')
        .where('status', isEqualTo: 'open')
        .limit(50)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _watch(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs.toList() ?? [];
        docs.sort((a, b) {
          final aDue = a.data()['dueAt'];
          final bDue = b.data()['dueAt'];
          final aT = aDue is Timestamp ? aDue.toDate() : DateTime(2099);
          final bT = bDue is Timestamp ? bDue.toDate() : DateTime(2099);
          return aT.compareTo(bT);
        });
        final dueSoon = docs.where((d) {
          final v = d.data()['dueAt'];
          if (v is! Timestamp) return false;
          return v.toDate().difference(DateTime.now()).inDays <= 7;
        }).length;
        final holds =
            docs.where((d) => d.data()['legalHold'] == true).length;
        final urgent = docs.isNotEmpty;

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: urgent
                  ? 'Priority: rights desk'
                  : 'Rights desk is clear',
              detail:
                  'UK GDPR / NDPA subject-access and related requests. Fulfil exports, set holds, mark fulfilled.',
              progress: urgent ? 0.25 : 1.0,
              progressLabel: urgent
                  ? '${docs.length} open · $dueSoon due within 7 days'
                  : 'No open rights requests',
              urgent: urgent,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 2) /
                        3
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.verifiedUser,
                      label: 'Open',
                      value: '${docs.length}',
                      detail: 'Active requests',
                      accent: urgent
                          ? Theme.of(context).colorScheme.error
                          : GudGideColors.success,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.warning,
                      label: 'Due soon',
                      value: '$dueSoon',
                      detail: 'Within 7 days',
                      accent: GudGideColors.goldBright,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.lockOpen,
                      label: 'Holds',
                      value: '$holds',
                      detail: 'Legal hold on',
                      accent: GudGideColors.primary,
                      onTap: () {},
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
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
            else if (docs.isEmpty)
              const AppSectionCard(
                title: 'Nothing open',
                child: Text('No open rights requests.'),
              )
            else
              for (final doc in docs)
                AppSectionCard(
                  title: '${doc.data()['type'] ?? 'request'} · ${doc.id}',
                  child: _RightsTile(id: doc.id, data: doc.data()),
                ),
          ],
        );
      },
    );
  }
}

class _RightsTile extends StatefulWidget {
  const _RightsTile({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  @override
  State<_RightsTile> createState() => _RightsTileState();
}

class _RightsTileState extends State<_RightsTile> {
  final _service = RightsService();
  bool _busy = false;

  String get _type => '${widget.data['type'] ?? ''}';
  String get _email => '${widget.data['email'] ?? ''}';
  bool get _hold => widget.data['legalHold'] == true;

  DateTime? get _due {
    final v = widget.data['dueAt'];
    return v is Timestamp ? v.toDate() : null;
  }

  bool get _dueSoon {
    final d = _due;
    if (d == null) return false;
    return d.difference(DateTime.now()).inDays <= 7;
  }

  Future<void> _run(
    Future<RightsResult> Function() action,
    String okMsg,
  ) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.ok ? okMsg : (result.message ?? 'Failed')),
      ),
    );
    if (result.ok &&
        result.message != null &&
        result.message!.startsWith('http')) {
      await Clipboard.setData(ClipboardData(text: result.message!));
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download link copied')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dueIso = _due?.toUtc().toIso8601String();
    final dueLabel =
        dueIso != null && dueIso.length >= 10 ? dueIso.substring(0, 10) : '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_dueSoon)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: KnowledgeStatusTag(
              label: 'Due soon',
              kind: KnowledgeStatusKind.urgent,
            ),
          ),
        Text(
          '${_email.isEmpty ? '(no email)' : _email} · due $dueLabel'
          '${_hold ? ' · LEGAL HOLD' : ''}',
          style: GudGideChromeText.description(context),
        ),
        if ('${widget.data['detail'] ?? ''}'.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('“${widget.data['detail']}”', style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                        () => _service.updateRequest(
                          requestId: widget.id,
                          legalHold: !_hold,
                        ),
                        _hold ? 'Hold released' : 'Legal hold set',
                      ),
              child: Text(_hold ? 'Release hold' : 'Set legal hold'),
            ),
            if (_type == 'access' || _type == 'portability')
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () => _run(
                          () => _service.fulfilExport(requestId: widget.id),
                          'Export ready',
                        ),
                child: const Text('Fulfil export'),
              ),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                        () => _service.updateRequest(
                          requestId: widget.id,
                          status: 'fulfilled',
                          art19RecipientId: 'google_firebase',
                          art19Status: 'disproportionate',
                          art19Note:
                              'Controller systems only; no separate partner disclosure',
                        ),
                        'Marked fulfilled',
                      ),
              child: const Text('Mark fulfilled'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                        () => _service.updateRequest(
                          requestId: widget.id,
                          extendMonths: 2,
                        ),
                        'Extended by 2 months',
                      ),
              child: const Text('+2 months'),
            ),
          ],
        ),
      ],
    );
  }
}
