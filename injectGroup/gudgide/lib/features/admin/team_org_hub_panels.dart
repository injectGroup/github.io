import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff meetings (Workspace chrome language — not member calendar data).
class TeamMeetingsPanel extends StatelessWidget {
  const TeamMeetingsPanel({
    super.key,
    required this.session,
    this.firestore,
  });

  final SessionState session;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    final isSuper = session.roles.contains('superAdmin');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Meetings',
          child: Text(
            'Staff rituals stored in orgMeetings — separate from member '
            'Workspace calendars.',
            style: GudGideChromeText.description(context),
          ),
        ),
        if (isSuper)
          AppSectionCard(
            title: 'Add meeting',
            child: _MeetingForm(session: session),
          ),
        AppSectionCard(
          title: 'Upcoming',
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('orgMeetings')
                .orderBy('startsAtMs', descending: false)
                .limit(30)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Text('No meetings yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${doc.data()['title'] ?? 'Meeting'}'),
                      subtitle: Text(
                        [
                          if (doc.data()['departmentId'] != null)
                            GudGideOrg.departmentLabel(
                              '${doc.data()['departmentId']}',
                            ),
                          if (doc.data()['startsAtMs'] != null)
                            DateTime.fromMillisecondsSinceEpoch(
                              (doc.data()['startsAtMs'] as num).toInt(),
                            ).toIso8601String().substring(0, 16),
                        ].join(' · '),
                      ),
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

class _MeetingForm extends StatefulWidget {
  const _MeetingForm({required this.session});
  final SessionState session;

  @override
  State<_MeetingForm> createState() => _MeetingFormState();
}

class _MeetingFormState extends State<_MeetingForm> {
  final _title = TextEditingController();
  String? _deptId;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || _title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final start = DateTime.now().add(const Duration(days: 1));
      await FirebaseFunctions.instance.httpsCallable('upsertOrgMeeting').call({
        'title': _title.text.trim(),
        'departmentId': _deptId,
        'startsAtMs': start.millisecondsSinceEpoch,
        'endsAtMs':
            start.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      });
      _title.clear();
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meeting saved.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? e.code)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _title,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          // ignore: deprecated_member_use
          value: _deptId,
          decoration: const InputDecoration(
            labelText: 'Department (optional)',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('All / company')),
            for (final d in GudGideOrg.departments)
              DropdownMenuItem(value: d.id, child: Text(d.label)),
          ],
          onChanged: (v) => setState(() => _deptId = v),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save meeting'),
        ),
      ],
    );
  }
}

/// Targets / OKRs from metrics collection.
class TeamTargetsPanel extends StatelessWidget {
  const TeamTargetsPanel({
    super.key,
    required this.session,
    this.firestore,
  });

  final SessionState session;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    final isSuper = session.roles.contains('superAdmin');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Targets / OKRs',
          child: Text(
            'Canonical metrics rows shared with Dashboard KPIs when linked.',
            style: GudGideChromeText.description(context),
          ),
        ),
        if (isSuper)
          AppSectionCard(
            title: 'Add metric',
            child: _MetricForm(),
          ),
        AppSectionCard(
          title: 'Metrics',
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db.collection('metrics').limit(40).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Text('No metrics yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${doc.data()['label'] ?? doc.id}'),
                      subtitle: Text(
                        [
                          if (doc.data()['value'] != null)
                            'value ${doc.data()['value']}',
                          if (doc.data()['target'] != null)
                            'target ${doc.data()['target']}',
                          if ('${doc.data()['unit'] ?? ''}'.isNotEmpty)
                            '${doc.data()['unit']}',
                        ].join(' · '),
                      ),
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

class _MetricForm extends StatefulWidget {
  @override
  State<_MetricForm> createState() => _MetricFormState();
}

class _MetricFormState extends State<_MetricForm> {
  final _id = TextEditingController();
  final _label = TextEditingController();
  final _value = TextEditingController();
  final _target = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _id.dispose();
    _label.dispose();
    _value.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || _id.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await FirebaseFunctions.instance.httpsCallable('upsertOrgMetric').call({
        'metricId': _id.text.trim(),
        'label': _label.text.trim().isEmpty ? _id.text.trim() : _label.text.trim(),
        'value': double.tryParse(_value.text.trim()),
        'target': double.tryParse(_target.text.trim()),
      });
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Metric saved.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? e.code)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _id,
          decoration: const InputDecoration(
            labelText: 'Metric id',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _label,
          decoration: const InputDecoration(
            labelText: 'Label',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Value',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _target,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Target',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save metric'),
        ),
      ],
    );
  }
}

/// Promotions evidence — never auto-grants privilege packs.
class TeamPromotionsPanel extends StatelessWidget {
  const TeamPromotionsPanel({
    super.key,
    required this.session,
    this.firestore,
  });

  final SessionState session;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    final isSuper = session.roles.contains('superAdmin');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Promotions',
          child: Text(
            'Evidence packs for career moves. Privilege packs stay separate — '
            'never auto-granted from a promotion case.',
            style: GudGideChromeText.description(context),
          ),
        ),
        if (isSuper)
          AppSectionCard(
            title: 'New case',
            child: _PromotionForm(),
          ),
        AppSectionCard(
          title: 'Open cases',
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('promotionCases')
                .orderBy('createdAt', descending: true)
                .limit(30)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('${snapshot.error}');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Text('No promotion cases yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${doc.data()['title'] ?? 'Case'}'),
                      subtitle: Text(
                        [
                          'subject ${doc.data()['subjectUid']}',
                          '${doc.data()['status'] ?? 'open'}',
                          if (doc.data()['grantsPrivileges'] == true)
                            'WARN grants privileges'
                          else
                            'no privilege grant',
                        ].join(' · '),
                      ),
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

class _PromotionForm extends StatefulWidget {
  @override
  State<_PromotionForm> createState() => _PromotionFormState();
}

class _PromotionFormState extends State<_PromotionForm> {
  final _subject = TextEditingController();
  final _title = TextEditingController();
  final _evidence = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _title.dispose();
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || _subject.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await FirebaseFunctions.instance
          .httpsCallable('createPromotionCase')
          .call({
        'subjectUid': _subject.text.trim(),
        'title': _title.text.trim(),
        'evidence': _evidence.text.trim(),
      });
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Promotion case opened.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? e.code)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _subject,
          decoration: const InputDecoration(
            labelText: 'Subject uid',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _title,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _evidence,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Evidence',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Open case'),
        ),
      ],
    );
  }
}

/// Employment-law checklist (ops/counsel gate before flipping the org flag).
class TeamEmploymentChecklistPanel extends StatelessWidget {
  const TeamEmploymentChecklistPanel({super.key});

  static const _items = [
    'Right to work (Immigration Act 2014) — check before start; retain copy',
    'Written statement of particulars (ERA 1996 s.1) — day one',
    'Worker vs employee vs contractor — document classification / IR35',
    'Working Time / NMW / pension auto-enrolment when eligible',
    'Equality Act — reasonable adjustments',
    'Staff data retention separate from member CRM',
    'Nigerian staff (RECAPTURE LTD) — local labour + NDPA transfer mechanism',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Employment checklist',
          child: Text(
            'Human gate before FeatureFlags.organization is flipped in '
            'production. Not legal advice — counsel/ops own sign-off.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Before go-live',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in _items)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.check_box_outline_blank, size: 20),
                  title: Text(item, style: Theme.of(context).textTheme.bodyMedium),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
