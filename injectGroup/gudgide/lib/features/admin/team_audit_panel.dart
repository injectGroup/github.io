import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Super-admin audit console — Knowledge Hub chrome (focus + KPIs + dense rows).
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

  static _AuditFamily _familyOf(String action) {
    if (_isPii(action)) return _AuditFamily.pii;
    if (_isPrivilege(action)) return _AuditFamily.privilege;
    return _AuditFamily.other;
  }

  Future<void> _resolveNames(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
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
        final display =
            '${data?['displayName'] ?? data?['legalName'] ?? ''}'.trim();
        next[uid] =
            display.isNotEmpty ? display : (email.isNotEmpty ? email : uid);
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

  String _humanAction(String action) {
    return switch (action) {
      'setAdminPrivileges' => 'Privileges updated',
      'privilege_auto_grant' => 'Privileges auto-granted',
      'org_move_staff' => 'Staff moved',
      'viewCustomerContactPii' => 'Contact PII viewed',
      'viewCustomerIdentityPii' => 'Identity PII viewed',
      'piiViewRateAnomaly' => 'PII view rate anomaly',
      _ => action
          .replaceAllMapped(
            RegExp(r'([a-z])([A-Z])'),
            (m) => '${m[1]} ${m[2]}',
          )
          .replaceAll('_', ' '),
    };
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

  (GudgideIcon, Color, KnowledgeStatusKind) _styleFor(
    String action,
    ColorScheme scheme,
  ) {
    final family = _familyOf(action);
    return switch (family) {
      _AuditFamily.pii => (
          GudgideIcon.visibilityOn,
          scheme.error,
          KnowledgeStatusKind.urgent,
        ),
      _AuditFamily.privilege => (
          GudgideIcon.lock,
          scheme.primary,
          KnowledgeStatusKind.inProgress,
        ),
      _AuditFamily.other || _AuditFamily.all => (
          GudgideIcon.insights,
          scheme.secondary,
          KnowledgeStatusKind.todo,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final since = DateTime.now().subtract(Duration(days: _days));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Admin audit',
          child: Text(
            'PII views and privilege changes across staff. Filter by family '
            'and window — dense rows, not a wall of cards.',
            style: GudGideChromeText.description(context),
          ),
        ),
        const SizedBox(height: KnowledgeHubChrome.sectionGap),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db
              .collection('adminAudit')
              .orderBy('at', descending: true)
              .limit(40)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return AppSectionCard(
                title: 'Could not load',
                child: Text(
                  '${snapshot.error}',
                  style: theme.textTheme.bodyMedium,
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final inWindow = snapshot.data!.docs.where((doc) {
              final at = doc.data()['at'];
              if (at is Timestamp && at.toDate().isBefore(since)) {
                return false;
              }
              return true;
            }).toList();

            var pii = 0;
            var priv = 0;
            var other = 0;
            for (final doc in inWindow) {
              switch (_familyOf('${doc.data()['action'] ?? ''}')) {
                case _AuditFamily.pii:
                  pii++;
                case _AuditFamily.privilege:
                  priv++;
                case _AuditFamily.other || _AuditFamily.all:
                  other++;
              }
            }
            final total = inWindow.length;

            final filtered = inWindow.where((doc) {
              final action = '${doc.data()['action'] ?? ''}';
              return switch (_family) {
                _AuditFamily.all => true,
                _AuditFamily.pii => _isPii(action),
                _AuditFamily.privilege => _isPrivilege(action),
                _AuditFamily.other =>
                  !_isPii(action) && !_isPrivilege(action),
              };
            }).toList();

            WidgetsBinding.instance.addPostFrameCallback((_) {
              _resolveNames(filtered);
            });

            final focusTitle = pii > 0
                ? 'PII activity in the last $_days days'
                : priv > 0
                    ? 'Privilege changes need a glance'
                    : total == 0
                        ? 'Audit board is clear'
                        : 'Routine admin events only';
            final focusDetail = total == 0
                ? 'No adminAudit rows in this window yet.'
                : '$pii PII · $priv privilege · $other other · showing ${filtered.length}';
            final urgent = pii > 0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KnowledgeFocusCard(
                  title: focusTitle,
                  detail: focusDetail,
                  progress: total == 0 ? 0 : (1 - (pii / total)).clamp(0.0, 1.0),
                  progressLabel: total == 0
                      ? 'Waiting for the first audited action'
                      : '${((1 - (pii / total)) * 100).round()}% non-PII share',
                  urgent: urgent,
                ),
                const SizedBox(height: KnowledgeHubChrome.sectionGap),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final tileW = w >= 720
                        ? (w - KnowledgeHubChrome.tileGap * 3) / 4
                        : (w - KnowledgeHubChrome.tileGap) / 2;
                    return Wrap(
                      spacing: KnowledgeHubChrome.tileGap,
                      runSpacing: KnowledgeHubChrome.tileGap,
                      children: [
                        KnowledgeKpiTile(
                          width: tileW,
                          icon: GudgideIcon.insights,
                          label: 'In window',
                          value: '$total',
                          detail: 'Last $_days days',
                          accent: scheme.secondary,
                          onTap: () =>
                              setState(() => _family = _AuditFamily.all),
                        ),
                        KnowledgeKpiTile(
                          width: tileW,
                          icon: GudgideIcon.visibilityOn,
                          label: 'PII views',
                          value: '$pii',
                          detail: pii == 0 ? 'None' : 'Needs attention',
                          accent: scheme.error,
                          onTap: () =>
                              setState(() => _family = _AuditFamily.pii),
                        ),
                        KnowledgeKpiTile(
                          width: tileW,
                          icon: GudgideIcon.lock,
                          label: 'Privileges',
                          value: '$priv',
                          detail: 'Grants & changes',
                          accent: scheme.primary,
                          onTap: () =>
                              setState(() => _family = _AuditFamily.privilege),
                        ),
                        KnowledgeKpiTile(
                          width: tileW,
                          icon: GudgideIcon.document,
                          label: 'Other',
                          value: '$other',
                          detail: 'Moves & ops',
                          accent: GudGideColors.goldBright,
                          onTap: () =>
                              setState(() => _family = _AuditFamily.other),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: KnowledgeHubChrome.sectionGap),
                AppSectionCard(
                  title: 'Filters',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Event family',
                        style: GudGideChromeText.sectionTitle(context),
                      ),
                      const SizedBox(height: 8),
                      KnowledgeFilterBar(
                        labels: const [
                          'All',
                          'PII',
                          'Privileges',
                          'Other',
                        ],
                        selectedIndex: _family.index,
                        onSelected: (i) => setState(
                          () => _family = _AuditFamily.values[i],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Time window',
                        style: GudGideChromeText.sectionTitle(context),
                      ),
                      const SizedBox(height: 8),
                      KnowledgeFilterBar(
                        labels: const ['7 days', '30 days', '90 days'],
                        selectedIndex: switch (_days) {
                          7 => 0,
                          90 => 2,
                          _ => 1,
                        },
                        onSelected: (i) => setState(() {
                          _days = switch (i) {
                            0 => 7,
                            2 => 90,
                            _ => 30,
                          };
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: KnowledgeHubChrome.sectionGap),
                AppSectionCard(
                  title: 'Recent events',
                  child: filtered.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(
                            children: [
                              AppIcon(
                                GudgideIcon.checkCircle,
                                size: 36,
                                color: scheme.outline,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No events for this filter',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Widen the window or switch family.',
                                style: GudGideChromeText.description(context),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < filtered.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color: scheme.outlineVariant
                                      .withValues(alpha: 0.45),
                                ),
                              _AuditEventRow(
                                data: filtered[i].data(),
                                actorLabel: _labelFor(
                                  '${filtered[i].data()['actorUid'] ?? ''}',
                                ),
                                targetLabel: _labelFor(
                                  '${filtered[i].data()['targetUid'] ?? ''}',
                                ),
                                title: _humanAction(
                                  '${filtered[i].data()['action'] ?? 'event'}',
                                ),
                                when: _fmtAt(filtered[i].data()['at']),
                                diff: _privilegeDiff(filtered[i].data()),
                                style: _styleFor(
                                  '${filtered[i].data()['action'] ?? ''}',
                                  scheme,
                                ),
                              ),
                            ],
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

class _AuditEventRow extends StatelessWidget {
  const _AuditEventRow({
    required this.data,
    required this.actorLabel,
    required this.targetLabel,
    required this.title,
    required this.when,
    required this.diff,
    required this.style,
  });

  final Map<String, dynamic> data;
  final String actorLabel;
  final String targetLabel;
  final String title;
  final String when;
  final String? diff;
  final (GudgideIcon, Color, KnowledgeStatusKind) style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, accent, tagKind) = style;
    final rawAction = '${data['action'] ?? ''}';
    final familyLabel = switch (_TeamAuditPanelState._familyOf(rawAction)) {
      _AuditFamily.pii => 'PII',
      _AuditFamily.privilege => 'Privilege',
      _AuditFamily.other || _AuditFamily.all => 'Ops',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: AppIcon(icon, size: 20, color: accent, forceSvg: true),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    KnowledgeStatusTag(label: familyLabel, kind: tagKind),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (actorLabel.isNotEmpty) 'by $actorLabel',
                    if (targetLabel.isNotEmpty) '→ $targetLabel',
                    if (when.isNotEmpty) when,
                  ].join(' · '),
                  style: GudGideChromeText.description(context),
                ),
                if (diff != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest
                          .withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      diff!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
