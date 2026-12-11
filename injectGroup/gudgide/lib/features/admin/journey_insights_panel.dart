import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/services/journey_insights_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Staff Insights: anonymised journeyInsights stream — hub chrome.
class JourneyInsightsPanel extends StatelessWidget {
  const JourneyInsightsPanel({super.key, this.service});

  final JourneyInsightsService? service;

  @override
  Widget build(BuildContext context) {
    final svc = service ?? JourneyInsightsService();
    return StreamBuilder<List<JourneyInsightRow>>(
      stream: svc.watchRecent(),
      builder: (context, snapshot) {
        final rows = snapshot.data ?? const <JourneyInsightRow>[];
        final uk = rows.where((r) => r.corridor.toUpperCase() == 'UK').length;
        final ng = rows.where((r) => r.corridor.toUpperCase() == 'NG').length;

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            KnowledgeFocusCard(
              title: rows.isEmpty
                  ? 'No journey insights yet'
                  : 'Recent journey signals',
              detail:
                  'Anonymised notes from Journey companion turns — use for curriculum and product gaps, not individual advice.',
              progress: rows.isEmpty ? 0.08 : 1.0,
              progressLabel: '${rows.length} recent insight${rows.length == 1 ? '' : 's'}',
              urgent: false,
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap * 2) /
                        3
                    : (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.route,
                      label: 'Recent',
                      value: '${rows.length}',
                      detail: 'Loaded window',
                      accent: GudGideColors.primary,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.flightTakeoff,
                      label: 'UK',
                      value: '$uk',
                      detail: 'Corridor tagged',
                      accent: GudGideColors.goldBright,
                      onTap: () {},
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.groups,
                      label: 'NG',
                      value: '$ng',
                      detail: 'Corridor tagged',
                      accent: GudGideColors.success,
                      onTap: () {},
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: KnowledgeHubChrome.sectionGap),
            if (snapshot.hasError)
              AppSectionCard(
                title: 'Could not load',
                child: Text('${snapshot.error}'),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (rows.isEmpty)
              const AppSectionCard(
                title: 'Empty',
                child: Text('No journey insights yet.'),
              )
            else
              for (final r in rows)
                KnowledgeItemCard(
                  title: r.title.isEmpty ? 'Insight' : r.title,
                  subtitle: [
                    if (r.corridor.isNotEmpty || r.pathway.isNotEmpty)
                      [r.corridor, r.pathway]
                          .where((e) => e.isNotEmpty)
                          .join(' · '),
                    if (r.summary.isNotEmpty)
                      r.summary.length > 100
                          ? '${r.summary.substring(0, 100).trim()}…'
                          : r.summary,
                    if (r.createdAt != null)
                      ProfileChangePolicy.formatDate(r.createdAt!),
                  ].where((e) => e.isNotEmpty).join(' · '),
                  statusLabel: r.corridor.isEmpty ? 'Insight' : r.corridor,
                  statusKind: KnowledgeStatusKind.completed,
                  leadingComplete: true,
                  openLabel: 'View',
                  onOpen: () {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: false,
                      builder: (ctx) => SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  r.title.isEmpty ? 'Insight' : r.title,
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  [
                                    if (r.corridor.isNotEmpty ||
                                        r.pathway.isNotEmpty)
                                      [r.corridor, r.pathway]
                                          .where((e) => e.isNotEmpty)
                                          .join(' · '),
                                    if (r.createdAt != null)
                                      ProfileChangePolicy.formatDate(
                                        r.createdAt!,
                                      ),
                                  ].where((e) => e.isNotEmpty).join(' · '),
                                  style: GudGideChromeText.description(ctx),
                                ),
                                const SizedBox(height: 12),
                                Text(r.summary),
                              ],
                            ),
                          ),
                        ),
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
