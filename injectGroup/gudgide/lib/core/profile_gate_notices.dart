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

  /// Private AI open denied because account basics are still incomplete.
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
        return 'You are about to interact with other people. '
            'We identify you to protect you and others — '
            'complete verification to join community chat.';
      case ProfileGateReason.postInChat:
        return 'You are about to post where other people can see you. '
            'We identify you to protect you and others — '
            'complete verification to post in chat.';
      case ProfileGateReason.discoverContact:
        return 'Complete your profile to request contact.';
      case ProfileGateReason.openPrivateAi:
        return 'Finish your account details to open Private AI.';
    }
  }

  static bool _isCommunityReason(ProfileGateReason reason) {
    switch (reason) {
      case ProfileGateReason.joinCommunity:
      case ProfileGateReason.postInChat:
      case ProfileGateReason.openCommunication:
      case ProfileGateReason.openNotification:
        return true;
      case ProfileGateReason.discoverContact:
      case ProfileGateReason.openPrivateAi:
        return false;
    }
  }

  /// Full prompt: lead + optional gap sentence (no PII beyond field names).
  static String messageFor({
    required SessionState session,
    required ProfileGateReason reason,
  }) {
    final lead = leadFor(reason);
    final gap = _isCommunityReason(reason)
        ? session.profile.identityGapSentence(session.corridor)
        : session.profile.accountGapSentence(session.corridor);
    if (gap == null || gap.isEmpty) {
      final fallback = reason == ProfileGateReason.openPrivateAi
          ? 'Open Profile to finish your phone and address.'
          : 'Open Profile to finish verification, or stay in chat and I can '
              'sort your ID into Settings for you.';
      return '$lead $fallback';
    }
    if (_isCommunityReason(reason)) {
      return '$lead $gap You can finish in Settings, or stay here and tell '
          'me your ID details so I can save them for you.';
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
