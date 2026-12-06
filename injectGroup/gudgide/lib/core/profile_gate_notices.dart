import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Why a Profile-readiness gate blocked the action the member just tried.
enum ProfileGateReason {
  /// Inbox / OS / FCM tap that needs community or another gated surface.
  openNotification,

  /// Reply / room deep link or ChatFocus while identity is incomplete.
  openCommunication,

  /// Trying to join or use Community Lounge.
  joinCommunity,

  /// Mentorship / stage-win share / other community posts.
  postInChat,

  /// Discover intro / contact while gated.
  discoverContact,

  /// Private AI open denied because identity is still incomplete.
  openPrivateAi,
}

/// Centralized Profile-readiness gate copy + TopNotice prompts.
///
/// Why: members miss transcript-only nudges and silent ChatFocus drops.
/// One helper keeps error/success chrome (`inlineNoticeSnackBar`) and wording
/// consistent across Chat, notifications, Journey, and Discover.
abstract final class ProfileGateNotices {
  /// Lead line for [reason] — never includes ID numbers or other PII.
  static String leadFor(ProfileGateReason reason) {
    switch (reason) {
      case ProfileGateReason.openNotification:
        return 'Complete your profile to open this notification.';
      case ProfileGateReason.openCommunication:
        return 'Complete your profile to see this communication.';
      case ProfileGateReason.joinCommunity:
        return 'Complete your profile to join community chat.';
      case ProfileGateReason.postInChat:
        return 'Complete your profile to post in chat.';
      case ProfileGateReason.discoverContact:
        return 'Complete your profile to request contact.';
      case ProfileGateReason.openPrivateAi:
        return 'Complete your profile to open Private AI.';
    }
  }

  /// Full prompt: lead + optional [identityGapSentence] (no PII beyond field names).
  static String messageFor({
    required SessionState session,
    required ProfileGateReason reason,
  }) {
    final lead = leadFor(reason);
    final gap = session.profile.identityGapSentence(session.corridor);
    if (gap == null || gap.isEmpty) {
      return '$lead Open Profile to finish verification.';
    }
    return '$lead $gap';
  }

  /// Whether [session] still needs Profile readiness for community surfaces.
  static bool isGated(SessionState session) => !session.canJoinCommunityChat;

  /// Shows a high-contrast error TopNotice that auto-dismisses.
  ///
  /// Optional Open Profile action deep-links to `profile.completion`.
  static void show(
    BuildContext context, {
    required SessionState session,
    required ProfileGateReason reason,
    bool offerOpenProfile = true,
    Duration duration = const Duration(seconds: 8),
    ColorScheme? scheme,
  }) {
    final message = messageFor(session: session, reason: reason);
    final barScheme = scheme ?? Theme.of(context).colorScheme;
    final action = !offerOpenProfile
        ? null
        : SnackBarAction(
            label: 'Open Profile',
            onPressed: () {
              // Why: completion deep link lands on Profile readiness work.
              unawaited(openAppNavTarget(context, 'profile.completion'));
            },
          );
    TopNoticeMessenger.of(context).showSnackBar(
      inlineNoticeSnackBarFromScheme(
        barScheme,
        message: message,
        kind: InlineNoticeKind.error,
        duration: duration,
        action: action,
      ),
    );
  }
}
