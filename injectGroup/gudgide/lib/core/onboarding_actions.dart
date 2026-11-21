/// Typed actions the onboarding LLM may propose, plus the client-side policy
/// gate that decides which of them are applied.
///
/// Why: the model owns the conversation (corrections, questions, navigation)
/// but must never write state directly. It proposes; this policy validates
/// against the current stage and the user's own words; the screen applies.
/// Mirrors `functions/lib/onboardingActions.js` (shape only) — this file is the
/// source of truth for what is actually allowed.
library;

/// Stage ids shared with the Cloud Function prompt (`_AccessGateStage.name`).
abstract final class OnboardingStageIds {
  static const firstName = 'firstName';
  static const lastName = 'lastName';
  static const email = 'email';
  static const confirmDetails = 'confirmDetails';
  static const password = 'password';
  static const existingAccount = 'existingAccount';

  /// Returning-user sign-in: the email is already known, ask for the password.
  static const signIn = 'signIn';

  /// Returning-user sign-in with a different email than the one remembered.
  static const signInEmail = 'signInEmail';
  static const awaitOtp = 'awaitOtp';
  static const nationalities = 'nationalities';
  static const currentResidence = 'currentResidence';
  static const corridor = 'corridor';
  static const household = 'household';

  /// Stages where a free-text turn may carry account-field actions.
  static const accountStages = {
    firstName,
    lastName,
    email,
    confirmDetails,
    password,
    existingAccount,
    awaitOtp,
  };
}

enum OnboardingActionType {
  setField('set_field'),
  clearField('clear_field'),
  gotoStage('goto_stage'),
  confirmDetails('confirm_details'),
  resendOtp('resend_otp'),
  changeEmail('change_email'),

  /// Email a password-reset link for the address on the sign-in screen.
  requestReset('request_reset'),

  /// Sign in with a different, already-registered email (not a new sign-up).
  switchSignInEmail('switch_sign_in_email'),
  block('block'),
  none('none');

  const OnboardingActionType(this.wire);

  final String wire;

  static OnboardingActionType? fromWire(String? raw) {
    final key = raw?.trim().toLowerCase();
    for (final t in values) {
      if (t.wire == key) return t;
    }
    return null;
  }
}

/// Account fields the model may edit from chat.
const onboardingEditableFields = {'firstName', 'lastName', 'email'};

/// Only reason the model may use for `block` — the 18+ gate stays UI-owned.
const onboardingBlockReasonUnder18 = 'under_18';

class OnboardingAction {
  const OnboardingAction({
    required this.type,
    this.field,
    this.value,
    this.stage,
    this.reason,
  });

  final OnboardingActionType type;
  final String? field;
  final String? value;
  final String? stage;
  final String? reason;

  /// Returns null for unknown action types so a hallucinated verb is dropped.
  static OnboardingAction? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final type = OnboardingActionType.fromWire(raw['type']?.toString());
    if (type == null) return null;
    String? clean(Object? v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return OnboardingAction(
      type: type,
      field: clean(raw['field']),
      value: clean(raw['value']),
      stage: clean(raw['stage']),
      reason: clean(raw['reason']),
    );
  }

  @override
  String toString() =>
      'OnboardingAction(${type.wire}, field: $field, value: $value, '
      'stage: $stage, reason: $reason)';
}

class RejectedOnboardingAction {
  const RejectedOnboardingAction(this.action, this.reason);

  final OnboardingAction action;

  /// Stable machine code, also fed back to the LLM on the one retry.
  final String reason;
}

class OnboardingReview {
  const OnboardingReview({required this.accepted, required this.rejected});

  final List<OnboardingAction> accepted;
  final List<RejectedOnboardingAction> rejected;

  /// Human-readable rejection digest for the LLM retry message.
  String get rejectionSummary => rejected
      .map((r) => '${r.action.type.wire}(${r.action.field ?? r.action.stage ?? ''}): ${r.reason}')
      .join('; ');
}

/// What the client knows right now — sent to the LLM and used by the policy.
class OnboardingSnapshot {
  const OnboardingSnapshot({
    required this.stage,
    this.firstName = '',
    this.lastName = '',
    this.email = '',
    this.accountCreated = false,
    this.emailVerified = false,
    this.detailsConfirmed = false,
  });

  final String stage;
  final String firstName;
  final String lastName;
  final String email;

  /// True once Firebase Auth has the account (password stage succeeded).
  final bool accountCreated;
  final bool emailVerified;
  final bool detailsConfirmed;

  OnboardingSnapshot copyWith({
    String? stage,
    String? firstName,
    String? lastName,
    String? email,
    bool? detailsConfirmed,
  }) {
    return OnboardingSnapshot(
      stage: stage ?? this.stage,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      accountCreated: accountCreated,
      emailVerified: emailVerified,
      detailsConfirmed: detailsConfirmed ?? this.detailsConfirmed,
    );
  }

  /// Payload for `ragChat`. Never contains passwords or confirmation codes.
  Map<String, dynamic> toMap() {
    return {
      'stage': stage,
      'collected': {
        if (firstName.isNotEmpty) 'firstName': firstName,
        if (lastName.isNotEmpty) 'lastName': lastName,
        if (email.isNotEmpty) 'email': email,
      },
      'accountCreated': accountCreated,
      'emailVerified': emailVerified,
      'detailsConfirmed': detailsConfirmed,
      'editableFields': OnboardingPolicy.editableFields(this).toList()..sort(),
      'allowedActions': OnboardingPolicy.allowedActions(this)
          .map((t) => t.wire)
          .toList()
        ..sort(),
      'gotoStages': OnboardingPolicy.gotoTargets(this).toList()..sort(),
    };
  }
}

abstract final class OnboardingPolicy {
  static const maxActionsPerReply = 4;

  static final _emailShape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _nameShape =
      RegExp(r"^[\p{L}\p{M}][\p{L}\p{M}'’.\- ]*$", unicode: true);

  static String? normalizeName(String raw) {
    final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.length < 2 || collapsed.length > 60) return null;
    if (collapsed.split(' ').length > 5) return null;
    if (!_nameShape.hasMatch(collapsed)) return null;
    return collapsed;
  }

  static String? normalizeEmail(String raw) {
    final value = raw.trim().toLowerCase();
    return _emailShape.hasMatch(value) ? value : null;
  }

  static final _negatedAccount = RegExp(
    r"\b(don'?t|do not|haven'?t|have not|never)\s+(yet\s+)?(have|got|made|created)\b.{0,12}\baccount\b|\bno\s+account\b|\bwithout\s+an?\s+account\b",
    caseSensitive: false,
  );

  static final _existingAccountClaims = [
    RegExp(
      r"\b(already|previously)\b.{0,30}\b(account|registered|signed ?up|member|log ?in|sign ?in)\b",
      caseSensitive: false,
    ),
    RegExp(
      r"\b(signed ?up|registered|joined|created)\b.{0,20}\b(before|earlier|previously)\b",
      caseSensitive: false,
    ),
    RegExp(
      r"\b(i|we)\s*(do\s+|'?ve\s+)?(have|got|own|made|created|opened|registered)\s+(an?|my|the)\s+(existing\s+|old\s+)?(gudgide\s+)?(account|login)\b",
      caseSensitive: false,
    ),
    RegExp(
      r"\b(want|need|like|wanna|trying|try)\s+(to\s+)?(log|sign)\s*-?\s*in\b",
      caseSensitive: false,
    ),
    RegExp(r"^\s*(please\s+)?(log|sign)\s*(me\s*)?-?\s*in\b", caseSensitive: false),
    RegExp(r"\b(where|how)\b.{0,15}\b(log|sign)\s*-?\s*in\b", caseSensitive: false),
    RegExp(r"\bexisting\s+(account|user|member)\b", caseSensitive: false),
    RegExp(r"\bi'?m\s+(already\s+)?(a\s+)?(member|registered)\b", caseSensitive: false),
  ];

  /// True when the user says they already have an account (or want to log in).
  ///
  /// Why: the app has no sign-in button on the new-visitor path, so this is
  /// decided on the client rather than left to the model, which used to answer
  /// "tap sign in". The caller then asks for the email and password in chat.
  static bool claimsExistingAccount(String message) {
    if (_negatedAccount.hasMatch(message)) return false;
    return _existingAccountClaims.any((p) => p.hasMatch(message));
  }

  /// First email address typed anywhere in [message], normalised; else null.
  static String? emailIn(String message) {
    final match = RegExp(r'[^\s@,;<>()]+@[^\s@,;<>()]+\.[^\s@,;<>()]+')
        .firstMatch(message);
    if (match == null) return null;
    return normalizeEmail(match.group(0)!.replaceAll(RegExp(r'[.!?]+$'), ''));
  }

  /// Stages where "I already have an account" switches to sign-in. Stages that
  /// already are sign-in, the confirmation code, or tap-only steps are excluded.
  static bool canSwitchToSignIn(String stage) => const {
        OnboardingStageIds.firstName,
        OnboardingStageIds.lastName,
        OnboardingStageIds.email,
        OnboardingStageIds.confirmDetails,
        OnboardingStageIds.password,
        OnboardingStageIds.existingAccount,
      }.contains(stage);

  static bool _preAccount(OnboardingSnapshot s) => !s.accountCreated;

  static Set<String> editableFields(OnboardingSnapshot s) {
    if (!OnboardingStageIds.accountStages.contains(s.stage)) return const {};
    // Why: once Auth owns the address, only change_email (re-signup) may touch it.
    return s.accountCreated ? const {'firstName', 'lastName'} : onboardingEditableFields;
  }

  static Set<OnboardingActionType> allowedActions(OnboardingSnapshot s) {
    // Why: sign-in is not account creation — no field edits or stage jumps,
    // only the two recovery moves. The password never reaches the guide.
    if (s.stage == OnboardingStageIds.signIn) {
      return const {
        OnboardingActionType.requestReset,
        OnboardingActionType.switchSignInEmail,
        OnboardingActionType.none,
      };
    }
    if (s.stage == OnboardingStageIds.signInEmail) {
      return const {
        OnboardingActionType.switchSignInEmail,
        OnboardingActionType.none,
      };
    }
    if (!OnboardingStageIds.accountStages.contains(s.stage)) {
      // clarifyProfile and structured taps: conversation only.
      return const {OnboardingActionType.none};
    }
    if (s.stage == OnboardingStageIds.awaitOtp) {
      return const {
        OnboardingActionType.setField,
        OnboardingActionType.resendOtp,
        OnboardingActionType.changeEmail,
        OnboardingActionType.block,
        OnboardingActionType.none,
      };
    }
    return {
      OnboardingActionType.setField,
      OnboardingActionType.clearField,
      OnboardingActionType.gotoStage,
      OnboardingActionType.block,
      OnboardingActionType.none,
      if (s.stage == OnboardingStageIds.confirmDetails)
        OnboardingActionType.confirmDetails,
      // Why: create-password may follow a prior Auth create that the UI
      // treated as failed — guide can still trigger the same reset path.
      if (s.stage == OnboardingStageIds.existingAccount ||
          (s.stage == OnboardingStageIds.password && s.email.trim().isNotEmpty))
        OnboardingActionType.requestReset,
    };
  }

  /// Earlier steps the user may reopen from chat (before the account exists).
  static Set<String> gotoTargets(OnboardingSnapshot s) {
    if (!_preAccount(s) ||
        !OnboardingStageIds.accountStages.contains(s.stage)) {
      return const {};
    }
    return const {
      OnboardingStageIds.firstName,
      OnboardingStageIds.lastName,
      OnboardingStageIds.email,
      OnboardingStageIds.nationalities,
      OnboardingStageIds.currentResidence,
      OnboardingStageIds.corridor,
      OnboardingStageIds.household,
    };
  }

  /// First account step still missing — stage is derived from state, so a
  /// correction at any point lands the user on the right question.
  static String nextAccountStage({
    required String firstName,
    required String lastName,
    required String email,
    required bool detailsConfirmed,
  }) {
    if (firstName.trim().isEmpty) return OnboardingStageIds.firstName;
    if (lastName.trim().isEmpty) return OnboardingStageIds.lastName;
    if (email.trim().isEmpty) return OnboardingStageIds.email;
    if (!detailsConfirmed) return OnboardingStageIds.confirmDetails;
    return OnboardingStageIds.password;
  }

  /// Validates [actions] sequentially against [snapshot]; later actions see the
  /// effect of earlier accepted ones (e.g. set first + last, then confirm).
  static OnboardingReview review(
    List<OnboardingAction> actions,
    OnboardingSnapshot snapshot, {
    required String userMessage,
  }) {
    final accepted = <OnboardingAction>[];
    final rejected = <RejectedOnboardingAction>[];
    var working = snapshot;
    final lowerMessage = userMessage.toLowerCase();

    for (final action in actions.take(maxActionsPerReply)) {
      final allowed = allowedActions(working);
      if (!allowed.contains(action.type)) {
        rejected.add(RejectedOnboardingAction(action, 'not_allowed_in_stage'));
        continue;
      }
      switch (action.type) {
        case OnboardingActionType.none:
          break;
        case OnboardingActionType.setField:
          final field = action.field;
          if (field == null || !editableFields(working).contains(field)) {
            rejected.add(RejectedOnboardingAction(action, 'field_not_editable'));
            continue;
          }
          final normalized = field == 'email'
              ? normalizeEmail(action.value ?? '')
              : normalizeName(action.value ?? '');
          if (normalized == null) {
            rejected.add(
              RejectedOnboardingAction(
                action,
                field == 'email' ? 'invalid_email' : 'invalid_name',
              ),
            );
            continue;
          }
          // Why: the model may tidy casing but never invent a value the user
          // did not type — blocks hallucinated names and injected rewrites.
          if (!lowerMessage.contains(normalized.toLowerCase())) {
            rejected.add(
              RejectedOnboardingAction(action, 'value_not_in_user_message'),
            );
            continue;
          }
          accepted.add(
            OnboardingAction(
              type: action.type,
              field: field,
              value: normalized,
            ),
          );
          working = _withField(working, field, normalized);
        case OnboardingActionType.clearField:
          final field = action.field;
          if (field == null ||
              !editableFields(working).contains(field) ||
              (working.accountCreated)) {
            rejected.add(RejectedOnboardingAction(action, 'field_not_editable'));
            continue;
          }
          accepted.add(OnboardingAction(type: action.type, field: field));
          working = _withField(working, field, '');
        case OnboardingActionType.gotoStage:
          final target = action.stage;
          if (target == null || !gotoTargets(working).contains(target)) {
            rejected.add(RejectedOnboardingAction(action, 'stage_not_reachable'));
            continue;
          }
          accepted.add(OnboardingAction(type: action.type, stage: target));
        case OnboardingActionType.confirmDetails:
          final complete = working.firstName.isNotEmpty &&
              working.lastName.isNotEmpty &&
              working.email.isNotEmpty;
          if (!complete) {
            rejected.add(RejectedOnboardingAction(action, 'details_incomplete'));
            continue;
          }
          accepted.add(OnboardingAction(type: action.type));
          working = working.copyWith(detailsConfirmed: true);
        case OnboardingActionType.resendOtp:
          accepted.add(OnboardingAction(type: action.type));
        case OnboardingActionType.changeEmail:
          final normalized = normalizeEmail(action.value ?? '');
          if (normalized == null) {
            rejected.add(RejectedOnboardingAction(action, 'invalid_email'));
            continue;
          }
          if (normalized == working.email.trim().toLowerCase()) {
            rejected.add(RejectedOnboardingAction(action, 'same_email'));
            continue;
          }
          if (!lowerMessage.contains(normalized)) {
            rejected.add(
              RejectedOnboardingAction(action, 'value_not_in_user_message'),
            );
            continue;
          }
          accepted.add(
            OnboardingAction(type: action.type, value: normalized),
          );
        case OnboardingActionType.requestReset:
          // Why: no value — the reset always goes to the address already on
          // screen, so the model can never aim a reset email at someone else.
          if (normalizeEmail(working.email) == null) {
            rejected.add(RejectedOnboardingAction(action, 'no_email'));
            continue;
          }
          accepted.add(OnboardingAction(type: action.type));
        case OnboardingActionType.switchSignInEmail:
          final normalized = normalizeEmail(action.value ?? '');
          if (normalized == null) {
            rejected.add(RejectedOnboardingAction(action, 'invalid_email'));
            continue;
          }
          if (normalized == working.email.trim().toLowerCase()) {
            rejected.add(RejectedOnboardingAction(action, 'same_email'));
            continue;
          }
          if (!lowerMessage.contains(normalized)) {
            rejected.add(
              RejectedOnboardingAction(action, 'value_not_in_user_message'),
            );
            continue;
          }
          accepted.add(
            OnboardingAction(type: action.type, value: normalized),
          );
          working = working.copyWith(email: normalized);
        case OnboardingActionType.block:
          if (action.reason != onboardingBlockReasonUnder18) {
            rejected.add(RejectedOnboardingAction(action, 'unknown_block_reason'));
            continue;
          }
          accepted.add(
            OnboardingAction(type: action.type, reason: action.reason),
          );
      }
    }
    return OnboardingReview(accepted: accepted, rejected: rejected);
  }

  static OnboardingSnapshot _withField(
    OnboardingSnapshot s,
    String field,
    String value,
  ) {
    final next = switch (field) {
      'firstName' => s.copyWith(firstName: value),
      'lastName' => s.copyWith(lastName: value),
      _ => s.copyWith(email: value),
    };
    // Any edit invalidates a previous "yes, that's right".
    return next.copyWith(detailsConfirmed: false);
  }
}
