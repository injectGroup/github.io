import 'package:flutter/material.dart';
import 'package:gudgide/services/journey_insights_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Staff Insights: anonymised journeyInsights stream.
class JourneyInsightsPanel extends StatelessWidget {
  const JourneyInsightsPanel({super.key, this.service});

  final JourneyInsightsService? service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final svc = service ?? JourneyInsightsService();
    return AppSectionCard(
      title: 'Journey insights',
      child: StreamBuilder<List<JourneyInsightRow>>(
        stream: svc.watchRecent(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text('Could not load insights: ${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final rows = snapshot.data!;
          if (rows.isEmpty) {
            return Text(
              'No journey insights yet',
              style: theme.textTheme.bodyMedium,
            );
          }
          return Column(
            children: [
              for (final r in rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  isThreeLine: true,
                  title: Text(r.title),
                  subtitle: Text(
                    [
                      if (r.corridor.isNotEmpty || r.pathway.isNotEmpty)
                        [r.corridor, r.pathway].where((e) => e.isNotEmpty).join(' · '),
                      r.summary,
                      if (r.createdAt != null) r.createdAt!.toIso8601String(),
                    ].where((e) => e.isNotEmpty).join('\n'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
