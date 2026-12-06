import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/moderation_flags_service.dart'
    show AdminOpsResult;
import 'package:gudgide/services/ops_admin_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// One open `accountDeletionRequests` row, as staff need it to follow up.
class DeletionRequestEntry {
  const DeletionRequestEntry({
    required this.id,
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.prefersPhone,
    required this.reasonLabel,
    required this.reasonDetail,
    required this.requestedAt,
    required this.dueAt,
    this.staffContactedAt,
    this.hasComplaint = false,
    this.priority = 'normal',
  });

  final String id;
  final String uid;
  final String name;
  final String email;
  final String phone;

  /// True only when the member chose a call *and* we hold a number to dial.
  final bool prefersPhone;
  final String reasonLabel;
  final String reasonDetail;
  final DateTime? requestedAt;
  final DateTime? dueAt;
  final DateTime? staffContactedAt;

  /// Member flagged this leave as a complaint (red priority).
  final bool hasComplaint;

  /// `high` for complaints, `normal` for standard exits.
  final String priority;

  bool get isComplaintPriority => hasComplaint;

  factory DeletionRequestEntry.fromMap(String id, Map<String, dynamic> data) {
    String text(String key) => '${data[key] ?? ''}'.trim();
    DateTime? time(String key) {
      final value = data[key];
      return value is Timestamp ? value.toDate() : null;
    }

    final phone = text('phone');
    // Why: legacy rows stored priority=high for every deletion; only the
    // explicit complaint flag (and new high+hasComplaint writes) are red.
    final hasComplaint = data['hasComplaint'] == true;
    final priority = hasComplaint ? 'high' : 'normal';
    return DeletionRequestEntry(
      id: id,
      uid: text('uid'),
      name: text('fullLegalName'),
      email: text('email'),
      phone: phone,
      prefersPhone: text('contactPreference') == 'phone' && phone.isNotEmpty,
      reasonLabel: text('reasonLabel').isEmpty ? 'Not given' : text('reasonLabel'),
      reasonDetail: text('reasonDetail'),
      requestedAt: time('requestedAt'),
      dueAt: time('dueAt'),
      staffContactedAt: time('staffContactedAt'),
      hasComplaint: hasComplaint,
      priority: priority,
    );
  }

  /// What the team should do first, in plain words.
  String get contactAction => prefersPhone
      ? 'Call $phone'
      : 'Email ${email.isEmpty ? '(no email on file)' : email}';

  /// Soonest deletion first: that member is the most urgent to reach.
  static int byUrgency(DeletionRequestEntry a, DeletionRequestEntry b) {
    final aDue = a.dueAt;
    final bDue = b.dueAt;
    if (aDue == null && bDue == null) return 0;
    if (aDue == null) return 1;
    if (bDue == null) return -1;
    return aDue.compareTo(bDue);
  }
}

/// Priority list of members who scheduled account deletion (Admin → Deletions).
/// The same request is also emailed to team@gudgide.com.
///
/// Why: a leaving member is only recoverable until the 30-day grace ends.
/// Complaint deletions use red; normal deletions use orange — both stay priority.
class DeletionRequestsPanel extends StatelessWidget {
  const DeletionRequestsPanel({super.key, this.firestore, this.requests});

  final FirebaseFirestore? firestore;

  /// Test seam; production reads Firestore.
  final Stream<List<DeletionRequestEntry>>? requests;

  Stream<List<DeletionRequestEntry>> _watchOpen() {
    final db = firestore ?? FirebaseFirestore.instance;
    // Why: a single equality filter needs no composite index; sorted client-side.
    return db
        .collection('accountDeletionRequests')
        .where('status', isEqualTo: 'scheduled')
        .limit(50)
        .snapshots()
        .map((snap) {
      final rows = snap.docs
          .map((d) => DeletionRequestEntry.fromMap(d.id, d.data()))
          .toList();
      return rows..sort(DeletionRequestEntry.byUrgency);
    });
  }

  static String _date(DateTime? value) {
    if (value == null) return '—';
    final utc = value.toUtc();
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    return '${utc.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return StreamBuilder<List<DeletionRequestEntry>>(
      stream: requests ?? _watchOpen(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <DeletionRequestEntry>[];
        final hasComplaint =
            items.any((item) => item.isComplaintPriority);
        final fill = hasComplaint
            ? scheme.errorContainer
            : GudGideColors.warning.withValues(alpha: 0.35);
        final onColor = hasComplaint
            ? scheme.onErrorContainer
            : scheme.onSurface;
        Widget body;
        if (snapshot.hasError) {
          body = Text(
            'Could not load deletion requests: ${snapshot.error}',
            style: theme.textTheme.bodyMedium?.copyWith(color: onColor),
          );
        } else if (!snapshot.hasData) {
          body = const Center(child: CircularProgressIndicator());
        } else if (items.isEmpty) {
          body = Text(
            'No open deletion requests',
            style: theme.textTheme.bodyMedium?.copyWith(color: onColor),
          );
        } else {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in items)
                _RequestTile(item: item, onColor: onColor),
            ],
          );
        }
        return Card(
          color: fill,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  items.isEmpty
                      ? 'Priority · Account deletion requests'
                      : 'Priority · Account deletion requests (${items.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: onColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasComplaint
                      ? 'Red = complaint. Orange = normal deletion. Reach out '
                          'before the date shown. Dismiss leaves the auto timeline; '
                          'after contact you can reinstate if they stay. '
                          'Also emailed to team@gudgide.com.'
                      : 'Orange = normal deletion (still priority). Reach out '
                          'before the date shown. Dismiss leaves the auto timeline; '
                          'after contact you can reinstate if they stay. '
                          'Also emailed to team@gudgide.com.',
                  style: theme.textTheme.bodySmall?.copyWith(color: onColor),
                ),
                const SizedBox(height: 12),
                body,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.item, required this.onColor});

  final DeletionRequestEntry item;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final who = item.name.isNotEmpty
        ? item.name
        : item.email.isNotEmpty
            ? item.email
            : item.id;
    final tileFill = item.isComplaintPriority
        ? scheme.errorContainer.withValues(alpha: 0.85)
        : GudGideColors.warning.withValues(alpha: 0.45);
    final tileOn = item.isComplaintPriority
        ? scheme.onErrorContainer
        : onColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: tileFill,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                who,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: tileOn,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                item.isComplaintPriority
                    ? 'Complaint deletion · priority'
                    : 'Normal deletion · priority',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: tileOn,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SelectableText(
                item.contactAction,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tileOn,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Why: ${item.reasonLabel}',
                style: theme.textTheme.bodyMedium?.copyWith(color: tileOn),
              ),
              if (item.reasonDetail.isNotEmpty)
                Text(
                  '“${item.reasonDetail}”',
                  style: theme.textTheme.bodyMedium?.copyWith(color: tileOn),
                ),
              Text(
                'Requested ${DeletionRequestsPanel._date(item.requestedAt)} · '
                'deletes ${DeletionRequestsPanel._date(item.dueAt)} · '
                'request ${item.id}'
                '${item.staffContactedAt != null ? ' · contacted ${DeletionRequestsPanel._date(item.staffContactedAt)}' : ''}',
                style: theme.textTheme.bodySmall?.copyWith(color: tileOn),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (item.staffContactedAt == null)
                    TextButton(
                      onPressed: () => _markContacted(context, item),
                      child: Text(
                        'Mark contacted',
                        style: TextStyle(color: tileOn),
                      ),
                    ),
                  if (item.staffContactedAt != null && item.uid.isNotEmpty)
                    TextButton(
                      onPressed: () => _convincedToStay(context, item),
                      child: Text(
                        'Convinced to stay',
                        style: TextStyle(color: tileOn),
                      ),
                    ),
                  TextButton(
                    onPressed: () => _dismiss(context, item),
                    child: Text(
                      'Dismiss',
                      style: TextStyle(color: tileOn),
                    ),
                  ),
                  if (item.uid.isNotEmpty)
                    TextButton(
                      onPressed: () => _eraseNow(context, item),
                      child: Text(
                        'Erase now',
                        style: TextStyle(color: tileOn),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmIdentity(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    String? body,
  }) async {
    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var checked = false;
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: Text(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (body != null) ...[
                    Text(body),
                    const SizedBox(height: 8),
                  ],
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: checked,
                    onChanged: (v) => setLocal(() => checked = v == true),
                    title: const Text(
                      'I verified the requester against the '
                      'registered email or phone on file',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                      checked ? () => Navigator.pop(ctx, true) : null,
                  child: Text(confirmLabel),
                ),
              ],
            );
          },
        );
      },
    );
    return verified == true;
  }

  void _showResult(BuildContext context, AdminOpsResult result, String okMsg) {
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok ? okMsg : (result.message ?? 'Could not update'),
        ),
      ),
    );
  }

  Future<void> _markContacted(
    BuildContext context,
    DeletionRequestEntry item,
  ) async {
    final verified = await _confirmIdentity(
      context,
      title: 'Verify identity',
      confirmLabel: 'Confirm contacted',
    );
    if (!verified || !context.mounted) return;
    final result = await OpsAdminService().markDeletionContacted(
      requestId: item.id,
      note: 'Contacted from Admin Deletions',
      identityVerified: true,
    );
    if (!context.mounted) return;
    _showResult(context, result, 'Marked contacted');
  }

  Future<void> _convincedToStay(
    BuildContext context,
    DeletionRequestEntry item,
  ) async {
    final verified = await _confirmIdentity(
      context,
      title: 'Convinced to stay',
      confirmLabel: 'Reinstate account',
      body:
          'Cancels the scheduled deletion. The member keeps their account. '
          'Confirm you verified identity and they agreed to stay.',
    );
    if (!verified || !context.mounted) return;
    final result = await OpsAdminService().cancelDeletionConvincedToStay(
      requestId: item.id,
      uid: item.uid,
      note: 'Staff convinced member to stay (Admin Deletions)',
      identityVerified: true,
    );
    if (!context.mounted) return;
    _showResult(context, result, 'Deletion cancelled — member reinstated');
  }

  Future<void> _dismiss(
    BuildContext context,
    DeletionRequestEntry item,
  ) async {
    final verified = await _confirmIdentity(
      context,
      title: 'Dismiss from queue',
      confirmLabel: 'Dismiss',
      body:
          'Removes this request from the Admin priority list. '
          'The account still deletes automatically on '
          '${DeletionRequestsPanel._date(item.dueAt)} unless the member '
          'signs in and cancels.',
    );
    if (!verified || !context.mounted) return;
    final result = await OpsAdminService().dismissDeletionRequest(
      requestId: item.id,
      note: 'Dismissed — leave for auto deletion timeline',
      identityVerified: true,
    );
    if (!context.mounted) return;
    _showResult(context, result, 'Dismissed — auto timeline will erase');
  }

  Future<void> _eraseNow(
    BuildContext context,
    DeletionRequestEntry item,
  ) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var checked = false;
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Erase now'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Runs the same anonymization as the '
                    'scheduled job, without waiting 30 days. '
                    'Type reason, verify identity, then confirm.',
                  ),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Reason',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: checked,
                    onChanged: (v) =>
                        setLocal(() => checked = v == true),
                    title: const Text(
                      'Identity verified against registered '
                      'email or phone',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                      checked ? () => Navigator.pop(ctx, true) : null,
                  child: const Text('ERASE NOW'),
                ),
              ],
            );
          },
        );
      },
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !context.mounted) return;
    final result = await OpsAdminService().eraseAccountNow(
      uid: item.uid,
      reason: reason,
      identityVerified: true,
    );
    if (!context.mounted) return;
    _showResult(
      context,
      result,
      'Erased (${result.message ?? item.id})',
    );
  }
}
