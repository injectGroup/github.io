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
