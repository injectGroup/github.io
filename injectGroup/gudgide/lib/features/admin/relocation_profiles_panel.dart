import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Staff view of Journey gap fields on `users/{uid}.relocationProfile`.
class RelocationProfilesPanel extends StatelessWidget {
  const RelocationProfilesPanel({
    super.key,
    this.firestore,
    this.canViewPersonalDetails = false,
  });

  final FirebaseFirestore? firestore;
  final bool canViewPersonalDetails;

  static const _labels = <String, String>{
    'highestQualification': 'Highest qualification',
    'institution': 'Institution',
    'course': 'Course',
    'grade': 'Grade',
    'jobTitle': 'Job title',
    'yearsExperience': 'Years experience',
    'salaryAmount': 'Salary amount',
    'salaryCurrency': 'Salary currency',
    'targetJob': 'Target job',
    'englishScore': 'English score',
    'professionalBody': 'Professional body',
    'fundingSource': 'Funding source',
    'openToOtherDestinations': 'Open to other destinations',
    'timelineNote': 'Timeline note',
    'otherNote': 'Other note',
  };

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    final canPii = canViewPersonalDetails;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db
          .collection('users')
          .orderBy('relocationProfile.updatedAt', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? const [];
        final rows = docs.where((d) {
          final rp = d.data()['relocationProfile'];
          return rp is Map && rp.isNotEmpty;
        }).toList();

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: rows.isEmpty
                  ? 'No relocation profiles yet'
                  : 'Relocation gap profiles',
              detail: canPii
                  ? 'Gap fields collected during Journey chat (for consultations).'
                  : 'Ops-safe relocation gaps — names and emails hidden for staff. Open a customer profile for service context.',
              progress: rows.isEmpty ? 0.08 : 1.0,
              progressLabel: '${rows.length} profile${rows.length == 1 ? '' : 's'} with gaps',
              urgent: false,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                return KnowledgeKpiTile(
                  width: constraints.maxWidth,
                  icon: GudgideIcon.flightTakeoff,
                  label: 'Profiles',
                  value: '${rows.length}',
                  detail: 'Recent with relocationProfile',
                  accent: GudGideColors.primary,
                  onTap: () {},
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text('${snapshot.error}'),
              )
            else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (rows.isEmpty)
              const AppSectionCard(
                title: 'Empty',
                child: Text('No relocation profiles yet.'),
              )
            else
              for (final doc in rows)
                Builder(
                  builder: (context) {
                    final data = doc.data();
                    final rp = Map<String, dynamic>.from(
                      data['relocationProfile'] as Map? ?? {},
                    );
                    final legal = '${data['fullLegalName'] ?? ''}'.trim();
                    final legacyName = [
                      data['firstName'],
                      data['lastName'],
                    ]
                        .whereType<String>()
                        .where((s) => s.trim().isNotEmpty)
                        .join(' ');
                    final email = '${data['email'] ?? ''}'.trim();
                    final pathway = '${data['pathway'] ?? ''}'.trim();
                    final corridor = '${data['corridor'] ?? ''}'.trim();
                    final planTier = '${data['planTier'] ?? 'free'}'.trim();
                    final title = CustomerDisplay.title(
                      canViewPersonalDetails: canPii,
                      uid: doc.id,
                      fullLegalName:
                          legal.isNotEmpty ? legal : legacyName,
                      email: email,
                      planTier: planTier,
                      corridor: corridor,
                      pathway: pathway,
                    );
                    final lines = <String>[];
                    for (final e in _labels.entries) {
                      final v = '${rp[e.key] ?? ''}'.trim();
                      if (v.isNotEmpty) lines.add('${e.value}: $v');
                    }
                    return KnowledgeItemCard(
                      title: title,
                      subtitle: [
                        if (!canPii)
                          CustomerDisplay.opsTitle(
                            planTier: planTier,
                            corridor: corridor,
                          ),
                        if (pathway.isNotEmpty) pathway,
                        ...lines.take(3),
                        if (lines.length > 3) '+${lines.length - 3} more',
                      ].join(' · '),
                      statusLabel: pathway.isEmpty ? 'Profile' : pathway,
                      statusKind: KnowledgeStatusKind.completed,
                      leadingComplete: true,
                      openLabel: 'Open',
                      onOpen: () => CustomerProfileScreen.open(
                        context,
                        uid: doc.id,
                        canViewPersonalDetails: canPii,
                      ),
                    );
                  },
                ),
          ],
        );
      },
    );
  }
}
