import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/admin/staff_guide_conversation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/app_section_card.dart';

export 'package:gudgide/features/admin/staff_guide_conversation.dart'
    show kStaffOpsSurface;

/// Knowledge → Guide: hub entry embedding the shared Staff Guide conversation.
class KnowledgeGuidePanel extends StatelessWidget {
  const KnowledgeGuidePanel({
    super.key,
    required this.session,
    this.rag,
    this.onOpenFloatingGuide,
  });

  final SessionState session;
  final RagClient? rag;
  final VoidCallback? onOpenFloatingGuide;

  @override
  Widget build(BuildContext context) {
    // Why: phone + Admin section bar + shell nav leaves too little height for a
    // rigid Column (focus + stacked KPIs + Expanded). Scroll like other Knowledge
    // panels so fixed conversation height never BOTTOM OVERFLOWs.
    return ListView(
      children: [
        KnowledgeFocusCard(
          title: 'Staff AI Guide',
          detail:
              'Quick questions across Admin menus. Prefer the floating Guide '
              'so it stays with you on every tab. Member chat cannot open Admin.',
          progress: 1.0,
          progressLabel: 'Training context · not member Chat',
          onTap: onOpenFloatingGuide,
        ),
        const SizedBox(height: KnowledgeHubChrome.sectionGap),
        if (onOpenFloatingGuide != null)
          Padding(
            padding: const EdgeInsets.only(bottom: KnowledgeHubChrome.sectionGap),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >=
                    AdaptiveBreakpoints.mediumMinWidth;
                final tileW = wide
                    ? (constraints.maxWidth - KnowledgeHubChrome.tileGap) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: KnowledgeHubChrome.tileGap,
                  runSpacing: KnowledgeHubChrome.tileGap,
                  children: [
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.chat,
                      label: 'Floating Guide',
                      value: 'Open',
                      detail: 'Stays across Admin tabs',
                      accent: GudGideColors.primary,
                      onTap: onOpenFloatingGuide!,
                    ),
                    KnowledgeKpiTile(
                      width: tileW,
                      icon: GudgideIcon.verified,
                      label: 'This tab',
                      value: 'Pinned',
                      detail: 'Conversation below',
                      accent: GudGideColors.goldBright,
                      onTap: () {},
                    ),
                  ],
                );
              },
            ),
          ),
        AppSectionCard(
          title: 'Conversation',
          bottomPadding: 12,
          child: StaffGuideConversation(
            session: session,
            rag: rag,
          ),
        ),
      ],
    );
  }
}
