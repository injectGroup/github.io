import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/chapters/chapter_shell.dart';
import 'package:gudgide/services/journey_service.dart';

/// Compatibility entry — Guided / Chapters opens [ChapterShell] (JRN-002).
class JourneyGuidedFlowScreen {
  JourneyGuidedFlowScreen._();

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyService journeyService,
    Map<String, dynamic>? relocationMilestones,
  }) {
    return ChapterShell.open(
      context,
      session: session,
      journeyService: journeyService,
      relocationMilestones: relocationMilestones,
    );
  }
}
