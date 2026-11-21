import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Staff view of Journey gap fields merged onto `users/{uid}.relocationProfile`.
class RelocationProfilesPanel extends StatelessWidget {
  const RelocationProfilesPanel({super.key, this.firestore});

  final FirebaseFirestore? firestore;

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
    return AppSectionCard(
      title: 'Relocation profiles',
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Gap fields collected during Journey chat (for consultations).',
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
                final legal =
                    '${data['fullLegalName'] ?? ''}'.trim();
                final legacyName = [
                  data['firstName'],
                  data['lastName'],
                ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
                final email = '${data['email'] ?? ''}'.trim();
                final name = legal.isNotEmpty
                    ? legal
                    : (legacyName.isNotEmpty
                        ? legacyName
                        : (email.isNotEmpty ? email : 'Unknown member'));
                final pathway = '${data['pathway'] ?? ''}'.trim();
                final lines = <String>[];
                for (final e in _labels.entries) {
                  final v = '${rp[e.key] ?? ''}'.trim();
                  if (v.isNotEmpty) lines.add('${e.value}: $v');
                }
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      if (email.isNotEmpty && email != name) email,
                      if (pathway.isNotEmpty) pathway,
                      ...lines.take(6),
                      if (lines.length > 6) '+${lines.length - 6} more',
                    ].join('\n'),
                  ),
                  isThreeLine: true,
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
