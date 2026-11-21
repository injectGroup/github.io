import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/onboarding_actions.dart';

OnboardingAction _set(String field, String value) => OnboardingAction(
      type: OnboardingActionType.setField,
      field: field,
      value: value,
    );

OnboardingSnapshot _at(
  String stage, {
  String first = '',
  String last = '',
  String email = '',
  bool accountCreated = false,
}) =>
    OnboardingSnapshot(
      stage: stage,
      firstName: first,
      lastName: last,
      email: email,
      accountCreated: accountCreated,
    );

void main() {
  group('OnboardingAction.fromMap', () {
    test('drops hallucinated action types', () {
      expect(OnboardingAction.fromMap({'type': 'delete_account'}), isNull);
      expect(OnboardingAction.fromMap('set_field'), isNull);
    });

    test('parses wire names and trims values', () {
      final action = OnboardingAction.fromMap({
        'type': 'SET_FIELD',
        'field': ' firstName ',
        'value': ' Ada ',
      });
      expect(action?.type, OnboardingActionType.setField);
      expect(action?.field, 'firstName');
      expect(action?.value, 'Ada');
    });
  });

  group('corrections', () {
    test('first-name correction at the last-name stage is accepted', () {
      final review = OnboardingPolicy.review(
        [_set('firstName', 'Abdulkadir')],
        _at('lastName', first: 'Abdulka'),
        userMessage: 'I made a mistake on my first name, it is “Abdulkadir”',
      );
      expect(review.rejected, isEmpty);
      expect(review.accepted.single.value, 'Abdulkadir');
    });

    test('full name yields first and last in one reply', () {
      final review = OnboardingPolicy.review(
        [_set('firstName', 'Ada'), _set('lastName', 'Okafor')],
        _at('firstName'),
        userMessage: 'Ada Okafor',
      );
      expect(review.accepted, hasLength(2));
    });

    test('hyphen, apostrophe, diacritic and multi-part names are valid', () {
      for (final name in [
        "O'Neil",
        'Adeyemi-Smith',
        'de la Cruz',
        'Nwosú',
        'Chukwuemeka Obi',
      ]) {
        expect(OnboardingPolicy.normalizeName(name), name, reason: name);
      }
    });

    test('questions, handles, digits and emails are not names', () {
      for (final bad in [
        'what if I do not want to',
        'ada99',
        'ada@example.com',
        'x',
        '😀😀',
        'a b c d e f',
      ]) {
        expect(OnboardingPolicy.normalizeName(bad), isNull, reason: bad);
      }
    });
  });

  group('guardrails', () {
    test('a value the user never typed is rejected', () {
      final review = OnboardingPolicy.review(
        [_set('firstName', 'Mallory')],
        _at('firstName'),
        userMessage: 'Ada',
      );
      expect(review.accepted, isEmpty);
      expect(review.rejected.single.reason, 'value_not_in_user_message');
    });

    test('invalid email shapes are rejected whatever the model says', () {
      for (final bad in ['a@', '@b.com', 'a@b', 'ada example@x.com']) {
        final review = OnboardingPolicy.review(
          [_set('email', bad)],
          _at('email', first: 'Ada', last: 'Okafor'),
          userMessage: bad,
        );
        expect(review.accepted, isEmpty, reason: bad);
        expect(review.rejected.single.reason, 'invalid_email', reason: bad);
      }
    });

    test('email is lower-cased', () {
      final review = OnboardingPolicy.review(
        [_set('email', 'Ada@Example.com')],
        _at('email', first: 'Ada', last: 'Okafor'),
        userMessage: 'use Ada@Example.com',
      );
      expect(review.accepted.single.value, 'ada@example.com');
    });

    test('once the account exists, email can only change via change_email', () {
      final review = OnboardingPolicy.review(
        [_set('email', 'new@example.com')],
        _at(
          'awaitOtp',
          first: 'Ada',
          last: 'Okafor',
          email: 'old@example.com',
          accountCreated: true,
        ),
        userMessage: 'new@example.com',
      );
      expect(review.accepted, isEmpty);
      expect(review.rejected.single.reason, 'field_not_editable');
    });

    test('names stay editable after registration, but cannot be cleared', () {
      final snapshot = _at(
        'awaitOtp',
        first: 'Ada',
        last: 'Okafor',
        email: 'ada@example.com',
        accountCreated: true,
      );
      expect(
        OnboardingPolicy.review(
          [_set('firstName', 'Adaeze')],
          snapshot,
          userMessage: 'sorry it is Adaeze',
        ).accepted,
        hasLength(1),
      );
      expect(
        OnboardingPolicy.review(
          const [
            OnboardingAction(
              type: OnboardingActionType.clearField,
              field: 'firstName',
            ),
          ],
          snapshot,
          userMessage: 'forget my name',
        ).accepted,
        isEmpty,
      );
    });

    test('at most four actions are considered per reply', () {
      final review = OnboardingPolicy.review(
        List.generate(6, (_) => _set('firstName', 'Ada')),
        _at('firstName'),
        userMessage: 'Ada',
      );
      expect(review.accepted, hasLength(OnboardingPolicy.maxActionsPerReply));
    });

    test('structured and clarify stages only allow conversation', () {
      final review = OnboardingPolicy.review(
        [_set('firstName', 'Ada')],
        _at('clarifyProfile'),
        userMessage: 'Ada',
      );
      expect(review.accepted, isEmpty);
      expect(review.rejected.single.reason, 'not_allowed_in_stage');
    });
  });

  group('navigation and gates', () {
    test('goto only reaches listed stages and only before sign-up', () {
      final pre = _at('confirmDetails', first: 'Ada', last: 'O', email: 'a@b.co');
      expect(
        OnboardingPolicy.review(
          [proposesGoto('currentResidence')],
          pre,
          userMessage: 'I live in Nigeria',
        ).accepted,
        hasLength(1),
      );
      expect(
        OnboardingPolicy.review(
          [proposesGoto('pathway')],
          pre,
          userMessage: 'change pathway',
        ).rejected.single.reason,
        'stage_not_reachable',
      );
      final post = _at('awaitOtp', accountCreated: true);
      expect(
        OnboardingPolicy.review(
          [proposesGoto('currentResidence')],
          post,
          userMessage: 'I live in Nigeria',
        ).accepted,
        isEmpty,
      );
    });

    test('block accepts only under_18', () {
      final snapshot = _at('firstName');
      expect(
        OnboardingPolicy.review(
          const [
            OnboardingAction(
              type: OnboardingActionType.block,
              reason: 'under_18',
            ),
          ],
          snapshot,
          userMessage: 'I am 16',
        ).accepted,
        hasLength(1),
      );
      expect(
        OnboardingPolicy.review(
          const [
            OnboardingAction(
              type: OnboardingActionType.block,
              reason: 'rude',
            ),
          ],
          snapshot,
          userMessage: 'whatever',
        ).rejected.single.reason,
        'unknown_block_reason',
      );
    });

    test('confirm_details needs all three fields and its own stage', () {
      const confirm = OnboardingAction(type: OnboardingActionType.confirmDetails);
      expect(
        OnboardingPolicy.review(
          const [confirm],
          _at('confirmDetails', first: 'Ada', last: 'O', email: 'a@b.co'),
          userMessage: 'yes',
        ).accepted,
        hasLength(1),
      );
      expect(
        OnboardingPolicy.review(
          const [confirm],
          _at('confirmDetails', first: 'Ada'),
          userMessage: 'yes',
        ).rejected.single.reason,
        'details_incomplete',
      );
      expect(
        OnboardingPolicy.review(
          const [confirm],
          _at('email', first: 'Ada', last: 'O', email: 'a@b.co'),
          userMessage: 'yes',
        ).rejected.single.reason,
        'not_allowed_in_stage',
      );
    });

    test('confirm followed by an edit in one reply is applied in order', () {
      final review = OnboardingPolicy.review(
        [
          const OnboardingAction(type: OnboardingActionType.confirmDetails),
          _set('email', 'fixed@example.com'),
        ],
        _at('confirmDetails', first: 'Ada', last: 'O', email: 'a@b.co'),
        userMessage: 'yes but use fixed@example.com',
      );
      expect(review.accepted, hasLength(2));
    });

    test('resend_otp and change_email only on the confirmation step', () {
      const resend = OnboardingAction(type: OnboardingActionType.resendOtp);
      expect(
        OnboardingPolicy.review(
          const [resend],
          _at('email'),
          userMessage: 'resend',
        ).rejected.single.reason,
        'not_allowed_in_stage',
      );
      final otp = _at(
        'awaitOtp',
        first: 'Ada',
        last: 'O',
        email: 'typo@example.com',
        accountCreated: true,
      );
      expect(
        OnboardingPolicy.review(const [resend], otp, userMessage: 'resend')
            .accepted,
        hasLength(1),
      );
      expect(
        OnboardingPolicy.review(
          [
            proposes(OnboardingActionType.changeEmail, value: 'right@example.com'),
          ],
          otp,
          userMessage: 'wrong address, use right@example.com',
        ).accepted.single.value,
        'right@example.com',
      );
      expect(
        OnboardingPolicy.review(
          [
            proposes(OnboardingActionType.changeEmail, value: 'typo@example.com'),
          ],
          otp,
          userMessage: 'typo@example.com',
        ).rejected.single.reason,
        'same_email',
      );
    });
  });

  group('nextAccountStage', () {
    String next({
      String first = '',
      String last = '',
      String email = '',
      bool confirmed = false,
    }) =>
        OnboardingPolicy.nextAccountStage(
          firstName: first,
          lastName: last,
          email: email,
          detailsConfirmed: confirmed,
        );

    test('asks for whatever is missing first, in order', () {
      expect(next(), 'firstName');
      expect(next(first: 'Ada'), 'lastName');
      expect(next(first: 'Ada', last: 'O'), 'email');
    });

    test('a corrected first name does not skip a missing last name', () {
      expect(next(first: 'Abdulkadir'), 'lastName');
    });

    test('read-back before password, and edits re-trigger it', () {
      expect(next(first: 'A', last: 'B', email: 'a@b.co'), 'confirmDetails');
      expect(
        next(first: 'A', last: 'B', email: 'a@b.co', confirmed: true),
        'password',
      );
    });
  });

  group('snapshot payload', () {
    test('never carries secrets and lists what the guide may do', () {
      final map = _at(
        'confirmDetails',
        first: 'Ada',
        last: 'Okafor',
        email: 'ada@example.com',
      ).toMap();
      expect(map['collected'], {
        'firstName': 'Ada',
        'lastName': 'Okafor',
        'email': 'ada@example.com',
      });
      expect(map['allowedActions'], contains('confirm_details'));
      expect(map['gotoStages'], contains('currentResidence'));
      expect(map.toString().toLowerCase(), isNot(contains('password')));
    });

    test('after sign-up the guide cannot reopen earlier steps', () {
      final map = _at('awaitOtp', accountCreated: true).toMap();
      expect(map['gotoStages'], isEmpty);
      expect(map['allowedActions'], containsAll(['resend_otp', 'change_email']));
    });
  });

  group('returning-user sign-in', () {
    const reset = OnboardingAction(type: OnboardingActionType.requestReset);

    OnboardingAction switchTo(String email) => OnboardingAction(
          type: OnboardingActionType.switchSignInEmail,
          value: email,
        );

    test('the sign-in stages offer only the recovery moves', () {
      expect(
        OnboardingPolicy.allowedActions(_at('signIn', email: 'ada@example.com')),
        {
          OnboardingActionType.requestReset,
          OnboardingActionType.switchSignInEmail,
          OnboardingActionType.none,
        },
      );
      expect(
        OnboardingPolicy.allowedActions(_at('signInEmail')),
        {OnboardingActionType.switchSignInEmail, OnboardingActionType.none},
      );
    });

    test('sign-in is not account creation: nothing is editable or reachable', () {
      final map = _at('signIn', email: 'ada@example.com').toMap();
      expect(map['editableFields'], isEmpty);
      expect(map['gotoStages'], isEmpty);
      expect(map['allowedActions'], isNot(contains('set_field')));
      expect(map['allowedActions'], isNot(contains('goto_stage')));
    });

    test('request_reset is accepted for the address on screen', () {
      final review = OnboardingPolicy.review(
        [reset],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'I forgot my password',
      );
      expect(review.rejected, isEmpty);
      expect(review.accepted.single.type, OnboardingActionType.requestReset);
      expect(review.accepted.single.value, isNull);
    });

    test('request_reset carries no address, so it cannot target someone else', () {
      final review = OnboardingPolicy.review(
        [
          const OnboardingAction(
            type: OnboardingActionType.requestReset,
            value: 'victim@example.com',
          ),
        ],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'reset victim@example.com please',
      );
      expect(review.accepted.single.value, isNull);
    });

    test('request_reset needs an address to send to', () {
      final review = OnboardingPolicy.review(
        [reset],
        _at('signIn'),
        userMessage: 'forgot my password',
      );
      expect(review.accepted, isEmpty);
      expect(review.rejected.single.reason, 'no_email');
    });

    test('request_reset is also allowed when sign-up hit an existing account', () {
      final review = OnboardingPolicy.review(
        [reset],
        _at('existingAccount', email: 'ada@example.com'),
        userMessage: 'I forgot it',
      );
      expect(review.accepted, hasLength(1));
    });

    test('request_reset is allowed on create-password when an email is known', () {
      final review = OnboardingPolicy.review(
        [reset],
        _at('password', email: 'ada@example.com'),
        userMessage: 'send me a reset link',
      );
      expect(review.accepted, hasLength(1));
    });

    test('request_reset is refused on an unrelated stage', () {
      final review = OnboardingPolicy.review(
        [reset],
        _at('firstName'),
        userMessage: 'I forgot my password',
      );
      expect(review.rejected.single.reason, 'not_allowed_in_stage');
    });

    test('switch_sign_in_email takes the address from the user message', () {
      final review = OnboardingPolicy.review(
        [switchTo('Other@Example.com')],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'I actually use other@example.com',
      );
      expect(review.accepted.single.value, 'other@example.com');
    });

    test('switch_sign_in_email refuses an address the user never typed', () {
      final review = OnboardingPolicy.review(
        [switchTo('other@example.com')],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'use my other email',
      );
      expect(review.rejected.single.reason, 'value_not_in_user_message');
    });

    test('switch_sign_in_email refuses the same or a malformed address', () {
      final same = OnboardingPolicy.review(
        [switchTo('ada@example.com')],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'ada@example.com',
      );
      expect(same.rejected.single.reason, 'same_email');

      final bad = OnboardingPolicy.review(
        [switchTo('not-an-email')],
        _at('signInEmail', email: 'ada@example.com'),
        userMessage: 'not-an-email',
      );
      expect(bad.rejected.single.reason, 'invalid_email');
    });

    test('a guide cannot use sign-in moves to edit names or jump stages', () {
      final review = OnboardingPolicy.review(
        [_set('firstName', 'Mallory'), proposesGoto('nationalities')],
        _at('signIn', email: 'ada@example.com'),
        userMessage: 'my name is Mallory, go back to nationalities',
      );
      expect(review.accepted, isEmpty);
      expect(
        review.rejected.map((r) => r.reason),
        everyElement('not_allowed_in_stage'),
      );
    });

    test('the sign-in snapshot never carries a password', () {
      final map = _at('signIn', email: 'ada@example.com').toMap();
      expect(map.toString().toLowerCase(), isNot(contains('password')));
    });
  });

  group('existing-account intent', () {
    test('detects people who say they already have an account', () {
      for (final said in [
        'I already have an account',
        'i have an account already',
        'Hi, I already registered with you',
        'I want to log in',
        'sign in please',
        'login',
        'how do I sign in?',
        'I signed up before',
        'I am an existing user',
        "I'm already a member",
      ]) {
        expect(OnboardingPolicy.claimsExistingAccount(said), isTrue, reason: said);
      }
    });

    test('ignores names, questions and people without an account', () {
      for (final said in [
        'Ada',
        'Abdulkadir Yusuf',
        'What do I do before I make an account?',
        "I don't have an account",
        'I have no account yet',
        'why do I need an account',
      ]) {
        expect(OnboardingPolicy.claimsExistingAccount(said), isFalse, reason: said);
      }
    });

    test('picks the email out of the same message', () {
      expect(
        OnboardingPolicy.emailIn('I already have an account, it is Ada@Mail.com.'),
        'ada@mail.com',
      );
      expect(OnboardingPolicy.emailIn('I already have an account'), isNull);
    });

    test('only switches from sign-up stages', () {
      expect(OnboardingPolicy.canSwitchToSignIn(OnboardingStageIds.email), isTrue);
      expect(OnboardingPolicy.canSwitchToSignIn(OnboardingStageIds.signIn), isFalse);
      expect(OnboardingPolicy.canSwitchToSignIn(OnboardingStageIds.awaitOtp), isFalse);
    });
  });
}

OnboardingAction proposesGoto(String stage) => OnboardingAction(
      type: OnboardingActionType.gotoStage,
      stage: stage,
    );

OnboardingAction proposes(
  OnboardingActionType type, {
  String? value,
}) =>
    OnboardingAction(type: type, value: value);
