import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/staff_guide_conversation.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/app_section_card.dart';

export 'package:gudgide/features/admin/staff_guide_conversation.dart'
    show kStaffOpsSurface;

/// Knowledge → Guide: thin entry that embeds the shared Staff Guide conversation.
///
/// Why: the floating Guide on [AdminScreen] is primary; this tab stays as
/// training context without a second divergent chatbot.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: AppSectionIntro(
            title: 'Staff AI Guide',
            child: Text(
              'Quick questions and directions across every Admin menu. Prefer '
              'the floating Guide (sparkle control) so it stays with you on '
              'every tab. Member chat still cannot open Admin.',
            ),
          ),
        ),
        if (onOpenFloatingGuide != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: onOpenFloatingGuide,
                child: const Text('Open floating Guide'),
              ),
            ),
          ),
        Expanded(
          child: AppSectionCard(
            title: 'Conversation',
            bottomPadding: 12,
            child: StaffGuideConversation(
              session: session,
              rag: rag,
            ),
          ),
        ),
      ],
    );
  }
}
