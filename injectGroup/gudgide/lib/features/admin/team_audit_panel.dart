import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Dense recent PII / privilege audit rows (super admin).
class TeamAuditPanel extends StatelessWidget {
  const TeamAuditPanel({super.key, this.firestore});

  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final db = firestore ?? FirebaseFirestore.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Admin audit',
          child: Text(
            'Recent staff PII views and privilege anomalies. Dense list — '
            'not a wall of cards.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Recent events',
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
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
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) {
                return const Text('No audit events yet.');
              }
              return Column(
                children: [
                  for (final doc in docs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${doc.data()['action'] ?? 'event'}'),
                      subtitle: Text(
                        [
                          if ('${doc.data()['actorUid'] ?? ''}'.isNotEmpty)
                            'by ${doc.data()['actorUid']}',
                          if ('${doc.data()['targetUid'] ?? ''}'.isNotEmpty)
                            'target ${doc.data()['targetUid']}',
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
