import 'package:gudgide/core/user_profile.dart';

/// How a protected profile field may change after it has been confirmed.
enum ChangeRuleKind {
  /// Locked after the first confirm; only support can unlock it.
  lockedAfterConfirm,

  /// May be corrected exactly once, then locked.
  onceOnly,

  /// May change again after [ProfileChangePolicy.cooldown].
  cooldown,
}

/// Result of asking "may this field change right now?".
class ChangeDecision {
  const ChangeDecision.allowed({this.rule})
      : allowed = true,
        reason = null,
        unlockAt = null,
        needsSupport = false;

  const ChangeDecision.blocked({
    required this.reason,
    this.rule,
    this.unlockAt,
    this.needsSupport = false,
  }) : allowed = false;

  final bool allowed;
  final ChangeRuleKind? rule;

  /// Human-readable why-not (null when [allowed]).
  final String? reason;

  /// For cooldowns: the first moment the field may change again.
  final DateTime? unlockAt;

  /// True when only a support request can unlock this field.
  final bool needsSupport;
}

/// Pure change rules for protected profile fields.
///
/// Why: the same table lives in `firestore.rules` (server) — keep both in sync
/// (see docs/design/profile-data-policy.md). A field with no confirm history is
/// "unconfirmed" and may be set once, so existing users are never locked out.
abstract final class ProfileChangePolicy {
  static const Duration cooldown = Duration(days: 30);

  static const Map<String, ChangeRuleKind> rules = {
    ProfileField.fullLegalName: ChangeRuleKind.onceOnly,
    ProfileField.nin: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.ninSlip: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.passportNumber: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.passportImage: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.ukIdNumber: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.ukIdImage: ChangeRuleKind.lockedAfterConfirm,
    ProfileField.phoneUk: ChangeRuleKind.cooldown,
    ProfileField.phoneNg: ChangeRuleKind.cooldown,
    ProfileField.addressUk: ChangeRuleKind.cooldown,
    ProfileField.addressNg: ChangeRuleKind.cooldown,
    ProfileField.email: ChangeRuleKind.cooldown,
  };

  static ChangeDecision evaluate(
    String field,
    UserProfile profile, {
    DateTime? now,
  }) {
    final rule = rules[field];
    if (rule == null) return const ChangeDecision.allowed();
    final meta = profile.metaFor(field);

    switch (rule) {
      case ChangeRuleKind.lockedAfterConfirm:
        if (meta.confirmedAt == null) {
          return const ChangeDecision.allowed(
            rule: ChangeRuleKind.lockedAfterConfirm,
          );
        }
        return const ChangeDecision.blocked(
          rule: ChangeRuleKind.lockedAfterConfirm,
          needsSupport: true,
          reason: 'Locked after confirmation to protect your identity. '
              'Contact support if this needs correcting.',
        );
      case ChangeRuleKind.onceOnly:
        if (meta.changeCount < 1) {
          return const ChangeDecision.allowed(rule: ChangeRuleKind.onceOnly);
        }
        return const ChangeDecision.blocked(
          rule: ChangeRuleKind.onceOnly,
          needsSupport: true,
          reason: 'Your legal name can only be corrected once. '
              'Contact support to change it again.',
        );
      case ChangeRuleKind.cooldown:
        final at = meta.confirmedAt;
        if (at == null) {
          return const ChangeDecision.allowed(rule: ChangeRuleKind.cooldown);
        }
        final unlock = at.add(cooldown);
        final clock = now ?? DateTime.now();
        if (!clock.isBefore(unlock)) {
          return const ChangeDecision.allowed(rule: ChangeRuleKind.cooldown);
        }
        return ChangeDecision.blocked(
          rule: ChangeRuleKind.cooldown,
          unlockAt: unlock,
          reason: 'Recently confirmed. You can change this again on '
              '${formatDate(unlock)}.',
        );
    }
  }

  /// Short, unambiguous date such as `3 Dec 2026`.
  static String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final d = date.toLocal();
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  /// Warning shown before a confirm that will start a lock or cooldown.
  static String? confirmWarning(String field) {
    final rule = rules[field];
    switch (rule) {
      case ChangeRuleKind.lockedAfterConfirm:
        return 'After you confirm, this can no longer be edited here. '
            'Check it carefully.';
      case ChangeRuleKind.onceOnly:
        return 'You can only correct this once. After this change it is locked.';
      case ChangeRuleKind.cooldown:
        return 'After you confirm, you cannot change this again for '
            '${cooldown.inDays} days.';
      case null:
        return null;
    }
  }
}
