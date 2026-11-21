import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Staff view of Journey gap fields merged onto `users/{uid}.relocationProfile`.
class RelocationProfilesPanel extends StatelessWidget {
  const RelocationProfilesPanel({
    super.key,
    this.firestore,
    this.canViewPersonalDetails = false,
  });

  final FirebaseFirestore? firestore;

  /// Super admin sees legal name / email; staff see opaque codes only.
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
    final theme = Theme.of(context);
    final canPii = canViewPersonalDetails;
    return AppSectionCard(
      title: 'Relocation profiles',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            canPii
                ? 'Gap fields collected during Journey chat (for consultations).'
                : 'Ops-safe relocation gaps — personal names and emails hidden '
                    'for staff (App Store privacy). Open a customer profile for '
                    'service context.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('users')
                .orderBy('relocationProfile.updatedAt', descending: true)
                .limit(20)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load relocation profiles: ${snapshot.error}',
                  style: theme.textTheme.bodyMedium,
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final docs = snapshot.data?.docs ?? const [];
              final rows = docs.where((d) {
                final rp = d.data()['relocationProfile'];
                return rp is Map && rp.isNotEmpty;
              }).toList();
              if (rows.isEmpty) {
                return const Text('No relocation profiles yet');
              }
              return Column(
                children: rows.map((doc) {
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
                  final title = CustomerDisplay.title(
                    canViewPersonalDetails: canPii,
                    uid: doc.id,
                    fullLegalName:
                        legal.isNotEmpty ? legal : legacyName,
                    email: email,
                  );
                  final pathway = '${data['pathway'] ?? ''}'.trim();
                  final lines = <String>[];
                  for (final e in _labels.entries) {
                    final v = '${rp[e.key] ?? ''}'.trim();
                    if (v.isNotEmpty) lines.add('${e.value}: $v');
                  }
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      [
                        if (canPii &&
                            email.isNotEmpty &&
                            email != title)
                          email,
                        if (!canPii) customerOpaqueCode(doc.id),
                        if (pathway.isNotEmpty) pathway,
                        ...lines.take(6),
                        if (lines.length > 6) '+${lines.length - 6} more',
                      ].join('\n'),
                    ),
                    isThreeLine: true,
                    trailing: const AppIcon(GudgideIcon.chevronRight),
                    onTap: () => CustomerProfileScreen.open(
                      context,
                      uid: doc.id,
                      canViewPersonalDetails: canPii,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
