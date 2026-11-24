import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Dense recent PII / privilege audit rows (super admin).
class TeamAuditPanel extends StatefulWidget {
  const TeamAuditPanel({super.key, this.firestore});

  final FirebaseFirestore? firestore;

  @override
  State<TeamAuditPanel> createState() => _TeamAuditPanelState();
}

enum _AuditFamily { all, pii, privilege, other }

class _TeamAuditPanelState extends State<TeamAuditPanel> {
  _AuditFamily _family = _AuditFamily.all;
  int _days = 30;
  Map<String, String> _names = const {};

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  static bool _isPii(String action) {
    final a = action.toLowerCase();
    return a.contains('pii') ||
        a.contains('viewcustomer') ||
        a == 'piiviewrateanomaly';
  }

  static bool _isPrivilege(String action) {
    final a = action.toLowerCase();
    return a.contains('privilege') ||
        a == 'privilege_auto_grant' ||
        a == 'setadminprivileges' ||
        a.contains('privileges');
  }

  Future<void> _resolveNames(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final uids = <String>{};
    for (final doc in docs) {
      final data = doc.data();
      final actor = '${data['actorUid'] ?? ''}'.trim();
      final target = '${data['targetUid'] ?? ''}'.trim();
      if (actor.isNotEmpty) uids.add(actor);
      if (target.isNotEmpty) uids.add(target);
    }
    final missing = uids.where((u) => !_names.containsKey(u)).toList();
    if (missing.isEmpty) return;
    final next = Map<String, String>.from(_names);
    // Why: page is capped at 40 rows — batch get is enough; no collection scan.
    await Future.wait(missing.map((uid) async {
      try {
        final snap = await _db.collection('users').doc(uid).get();
        final data = snap.data();
        final email = '${data?['email'] ?? ''}'.trim();
        final display = '${data?['displayName'] ?? data?['legalName'] ?? ''}'
            .trim();
        next[uid] = display.isNotEmpty
            ? display
            : (email.isNotEmpty ? email : uid);
      } catch (_) {
        next[uid] = uid;
      }
    }));
    if (!mounted) return;
    setState(() => _names = next);
  }

  String _labelFor(String? uid) {
    final id = (uid ?? '').trim();
    if (id.isEmpty) return '';
    return _names[id] ?? id;
  }

  String _fmtAt(dynamic raw) {
    DateTime? d;
    if (raw is Timestamp) d = raw.toDate();
    if (d == null) return '';
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}-$m-$day $h:$min';
  }

  String? _privilegeDiff(Map<String, dynamic> data) {
    final payload = data['payload'];
    if (payload is! Map) return null;
    final before = payload['before'];
    final after = payload['after'];
    final privileges = payload['privileges'];
    final pack = payload['packId'] ?? payload['suggestedPrivilegePackId'];
    final parts = <String>[];
    if (pack != null && '$pack'.isNotEmpty) {
      parts.add('pack $pack');
    }
    if (before is List || after is List) {
      final b = before is List ? before.map((e) => '$e').join(', ') : '—';
      final a = after is List ? after.map((e) => '$e').join(', ') : '—';
      parts.add('$b → $a');
    } else if (privileges is List) {
      parts.add(privileges.map((e) => '$e').join(', '));
    }
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final since = DateTime.now().subtract(Duration(days: _days));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Admin audit',
          child: Text(
            'Recent staff PII views and privilege changes. Names resolve when '
            'the user doc is readable; dense list — not a wall of cards.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Filters',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in _AuditFamily.values)
                    FilterChip(
                      label: Text(switch (f) {
                        _AuditFamily.all => 'All',
                        _AuditFamily.pii => 'PII',
                        _AuditFamily.privilege => 'Privileges',
                        _AuditFamily.other => 'Other',
                      }),
                      selected: _family == f,
                      onSelected: (_) => setState(() => _family = f),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final d in const [7, 30, 90])
                    ChoiceChip(
                      label: Text('$d days'),
                      selected: _days == d,
                      onSelected: (_) => setState(() => _days = d),
                    ),
                ],
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Recent events',
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _db
                .collection('adminAudit')
                .orderBy('at', descending: true)
                .limit(40)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Could not load audit: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final docs = snapshot.data!.docs.where((doc) {
                final data = doc.data();
                final at = data['at'];
                if (at is Timestamp && at.toDate().isBefore(since)) {
                  return false;
                }
                final action = '${data['action'] ?? ''}';
                return switch (_family) {
                  _AuditFamily.all => true,
                  _AuditFamily.pii => _isPii(action),
                  _AuditFamily.privilege => _isPrivilege(action),
                  _AuditFamily.other =>
                    !_isPii(action) && !_isPrivilege(action),
                };
              }).toList();

              if (docs.isEmpty) {
                return const Text('No audit events for this filter.');
              }

              WidgetsBinding.instance.addPostFrameCallback((_) {
                _resolveNames(docs);
              });

              return Column(
                children: [
                  for (final doc in docs)
                    Builder(
                      builder: (context) {
                        final data = doc.data();
                        final action = '${data['action'] ?? 'event'}';
                        final actor = _labelFor('${data['actorUid'] ?? ''}');
                        final target = _labelFor('${data['targetUid'] ?? ''}');
                        final diff = _privilegeDiff(data);
                        final when = _fmtAt(data['at']);
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(action),
                          subtitle: Text(
                            [
                              if (actor.isNotEmpty) 'by $actor',
                              if (target.isNotEmpty) 'target $target',
                              ?diff,
                              if (when.isNotEmpty) when,
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
