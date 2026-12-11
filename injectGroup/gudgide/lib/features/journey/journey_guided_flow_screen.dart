import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/guided/journey_guided_shell.dart';
import 'package:gudgide/services/journey_service.dart';

/// Compatibility entry — Guided path v2 lives in [JourneyGuidedShell].
class JourneyGuidedFlowScreen {
  JourneyGuidedFlowScreen._();

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyService journeyService,
    Map<String, dynamic>? relocationMilestones,
  }) {
    return JourneyGuidedShell.open(
      context,
      session: session,
      journeyService: journeyService,
      relocationMilestones: relocationMilestones,
    );
  }
}
