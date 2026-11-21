import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    return AppSectionCard(
      title: 'Rights requests',
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _watch(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text('Could not load: ${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final aDue = a.data()['dueAt'];
              final bDue = b.data()['dueAt'];
              final aT = aDue is Timestamp ? aDue.toDate() : DateTime(2099);
              final bT = bDue is Timestamp ? bDue.toDate() : DateTime(2099);
              return aT.compareTo(bT);
            });
          if (docs.isEmpty) {
            return const Text('No open rights requests');
          }
          return Column(
            children: [
              for (final doc in docs)
                _RightsTile(id: doc.id, data: doc.data()),
            ],
          );
        },
      ),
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

  Future<void> _run(Future<RightsResult> Function() action, String okMsg) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.ok ? okMsg : (result.message ?? 'Failed')),
      ),
    );
    if (result.ok && result.message != null && result.message!.startsWith('http')) {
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$_type · ${widget.id}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: _dueSoon ? theme.colorScheme.error : null,
            ),
          ),
          Text(
            '${_email.isEmpty ? '(no email)' : _email} · due $dueLabel'
            '${_hold ? ' · LEGAL HOLD' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          if ('${widget.data['detail'] ?? ''}'.trim().isNotEmpty)
            Text('“${widget.data['detail']}”', style: theme.textTheme.bodyMedium),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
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
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => _service.fulfilExport(requestId: widget.id),
                            'Export ready',
                          ),
                  child: const Text('Fulfil export'),
                ),
              TextButton(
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
          const Divider(),
        ],
      ),
    );
  }
}
