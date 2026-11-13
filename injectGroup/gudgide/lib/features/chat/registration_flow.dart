import 'dart:typed_data';

import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/identity_upload.dart';

/// Drives the General AI post-home registration + ID verification chat.
class RegistrationFlow {
  RegistrationFlow({
    AuthService? auth,
    IdentityUploadService? uploads,
  })  : _auth = auth ?? AuthService(),
        _uploads = uploads ?? IdentityUploadService();

  final AuthService _auth;
  final IdentityUploadService _uploads;

  void ensureStarted(SessionState session) {
    if (session.registrationFlowStarted || session.identityLevel >= 100) {
      return;
    }
    session.markRegistrationFlowStarted();
    session.setRegistrationStep(RegistrationChatStep.legalName);
    _pushAi(
      session,
      'Welcome to gudgide. Before community chat unlocks, I need your full '
      'legal registration details. What is your full legal name '
      '(as on your government ID)?',
    );
  }

  Future<void> handleUserText(SessionState session, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    _pushUser(session, trimmed);

    switch (session.registrationStep) {
      case RegistrationChatStep.idle:
      case RegistrationChatStep.legalName:
        await _onLegalName(session, trimmed);
        return;
      case RegistrationChatStep.email:
        await _onEmail(session, trimmed);
        return;
      case RegistrationChatStep.password:
        await _onPassword(session, trimmed);
        return;
      case RegistrationChatStep.awaitOtp:
        await _onOtp(session, trimmed);
        return;
      case RegistrationChatStep.phone:
        await _onPhone(session, trimmed);
        return;
      case RegistrationChatStep.address:
        await _onAddress(session, trimmed);
        return;
      case RegistrationChatStep.ukIdType:
        await _onUkIdType(session, trimmed);
        return;
      case RegistrationChatStep.ukIdNumber:
        await _onUkIdNumber(session, trimmed);
        return;
      case RegistrationChatStep.ukIdImage:
        _pushAi(
          session,
          'Please use the attach button to share a clear photo of your '
          '${session.profile.ukIdType == UkIdType.drivingLicence ? 'driving licence' : 'passport'}.',
        );
        return;
      case RegistrationChatStep.ngNin:
        await _onNgNin(session, trimmed);
        return;
      case RegistrationChatStep.ngNinImage:
        _pushAi(session, 'Please attach a clear photo of your NIN slip or card.');
        return;
      case RegistrationChatStep.ngPassport:
        await _onNgPassport(session, trimmed);
        return;
      case RegistrationChatStep.ngPassportImage:
        _pushAi(session, 'Please attach a clear photo of your passport bio page.');
        return;
      case RegistrationChatStep.complete:
        _pushAi(
          session,
          'Your registration and identity checks are complete. You can edit '
          'details anytime in Profile. Ask me anything about your journey.',
        );
        return;
    }
  }

  Future<void> handleImage(
    SessionState session, {
    required Uint8List bytes,
  }) async {
    final step = session.registrationStep;
    final needsImage = step == RegistrationChatStep.ukIdImage ||
        step == RegistrationChatStep.ngNinImage ||
        step == RegistrationChatStep.ngPassportImage;
    if (!needsImage) {
      _pushAi(
        session,
        'Thanks — I only need ID photos at the document step. '
        'Please answer the current question in text first.',
      );
      return;
    }

    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: '[Shared ID image]',
        corridor: session.corridor,
        at: DateTime.now(),
        localImageBytes: bytes,
      ),
    );

    try {
      final label = switch (step) {
        RegistrationChatStep.ukIdImage => 'uk_id',
        RegistrationChatStep.ngNinImage => 'nin',
        RegistrationChatStep.ngPassportImage => 'passport',
        _ => 'id',
      };
      final url = await _uploads.uploadIdentityImage(bytes: bytes, label: label);

      if (step == RegistrationChatStep.ukIdImage) {
        session.patchProfile((p) => p.copyWith(ukIdImageUrl: url));
        await _auth.persistProfile(session);
        session.setRegistrationStep(RegistrationChatStep.complete);
        _pushAi(
          session,
          'Got your ID image. Your profile is complete and community chat '
          'is unlocked. You can review or edit everything under Profile.',
        );
        return;
      }

      if (step == RegistrationChatStep.ngNinImage) {
        session.patchProfile((p) => p.copyWith(ninImageUrl: url));
        await _auth.persistProfile(session);
        session.setRegistrationStep(RegistrationChatStep.ngPassport);
        _pushAi(
          session,
          'NIN image saved. Now enter your passport number.',
        );
        return;
      }

      if (step == RegistrationChatStep.ngPassportImage) {
        session.patchProfile((p) => p.copyWith(passportImageUrl: url));
        await _auth.persistProfile(session);
        session.setRegistrationStep(RegistrationChatStep.complete);
        _pushAi(
          session,
          'Passport image saved. Your Nigeria identity pack is complete — '
          'community chat is unlocked. Edit details anytime in Profile.',
        );
      }
    } catch (e) {
      _pushAi(
        session,
        'I could not upload that image yet (${e.toString()}). '
        'Please try again, or add it later from Profile.',
      );
    }
  }

  Future<void> _onLegalName(SessionState session, String name) async {
    if (name.length < 3) {
      _pushAi(session, 'Please enter your full legal name (at least 3 characters).');
      return;
    }
    session.patchProfile((p) => p.copyWith(fullLegalName: name));
    session.setRegistrationStep(RegistrationChatStep.email);
    _pushAi(
      session,
      'Thanks, $name. What email address should we use for your account?',
    );
  }

  Future<void> _onEmail(SessionState session, String email) async {
    if (!_looksLikeEmail(email)) {
      _pushAi(session, 'That does not look like an email. Please try again.');
      return;
    }
    session.patchProfile((p) => p.copyWith(email: email.trim()));
    session.setRegistrationStep(RegistrationChatStep.password);
    _pushAi(
      session,
      'Got it. Create a password (at least 8 characters). '
      'I will not show it in the chat history to others.',
    );
  }

  Future<void> _onPassword(SessionState session, String password) async {
    if (password.length < 8) {
      _pushAi(session, 'Password must be at least 8 characters.');
      return;
    }
    try {
      await _auth.registerWithEmailPassword(
        session: session,
        email: session.profile.email,
        password: password,
        fullLegalName: session.profile.fullLegalName,
      );
      final debugCode = await _auth.sendRegistrationOtp(session);
      session.setRegistrationStep(RegistrationChatStep.awaitOtp);
      final hint = debugCode == null
          ? 'Check your inbox for a confirmation number, then type it here.'
          : 'We emailed a confirmation number to ${session.profile.email}. '
              'Type that code here to confirm. '
              '(Dev preview code: $debugCode)';
      _pushAi(session, hint);
    } catch (e) {
      _pushAi(
        session,
        'I could not create the account yet: ${e.toString()}. '
        'If this email is already registered, try a different one or sign in from Settings.',
      );
    }
  }

  Future<void> _onOtp(SessionState session, String code) async {
    final ok = await _auth.verifyRegistrationOtp(session: session, code: code);
    if (!ok) {
      _pushAi(session, 'That code did not match. Please check your email and try again.');
      return;
    }
    session.setRegistrationStep(RegistrationChatStep.phone);
    _pushAi(
      session,
      'Email confirmed. What is your mobile phone number '
      '(include country code, e.g. +44 or +234)?',
    );
  }

  Future<void> _onPhone(SessionState session, String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.length < 8) {
      _pushAi(session, 'Please enter a valid phone number with country code.');
      return;
    }
    session.patchProfile((p) => p.copyWith(phone: phone.trim()));
    session.setRegistrationStep(RegistrationChatStep.address);
    _pushAi(session, 'Thanks. What is your full residential address?');
  }

  Future<void> _onAddress(SessionState session, String address) async {
    if (address.trim().length < 8) {
      _pushAi(session, 'Please enter your full address including city / postcode.');
      return;
    }
    session.patchProfile((p) => p.copyWith(fullAddress: address.trim()));
    await _auth.persistProfile(session);

    if (session.corridor == Corridor.uk) {
      session.setRegistrationStep(RegistrationChatStep.ukIdType);
      _pushAi(
        session,
        'For UK verification, do you want to use a driving licence or a passport? '
        'Reply “licence” or “passport”.',
      );
    } else {
      session.setRegistrationStep(RegistrationChatStep.ngNin);
      _pushAi(
        session,
        'For Nigeria verification, enter your NIN (National Identification Number).',
      );
    }
  }

  Future<void> _onUkIdType(SessionState session, String text) async {
    final lower = text.toLowerCase();
    if (lower.contains('licen') || lower.contains('driver')) {
      session.patchProfile((p) => p.copyWith(ukIdType: UkIdType.drivingLicence));
    } else if (lower.contains('passport')) {
      session.patchProfile((p) => p.copyWith(ukIdType: UkIdType.passport));
    } else {
      _pushAi(session, 'Please reply with “licence” or “passport”.');
      return;
    }
    session.setRegistrationStep(RegistrationChatStep.ukIdNumber);
    _pushAi(
      session,
      'Enter the number from your '
      '${session.profile.ukIdType == UkIdType.drivingLicence ? 'driving licence' : 'passport'}.',
    );
  }

  Future<void> _onUkIdNumber(SessionState session, String number) async {
    if (number.trim().length < 5) {
      _pushAi(session, 'That number looks too short. Please check and retry.');
      return;
    }
    session.patchProfile((p) => p.copyWith(ukIdNumber: number.trim()));
    await _auth.persistProfile(session);
    session.setRegistrationStep(RegistrationChatStep.ukIdImage);
    _pushAi(
      session,
      'Now share a clear photo of that document using the attach button.',
    );
  }

  Future<void> _onNgNin(SessionState session, String nin) async {
    final cleaned = nin.replaceAll(RegExp(r'\s'), '');
    if (cleaned.length < 8) {
      _pushAi(session, 'Please enter a valid NIN.');
      return;
    }
    session.patchProfile((p) => p.copyWith(nin: cleaned));
    await _auth.persistProfile(session);
    session.setRegistrationStep(RegistrationChatStep.ngNinImage);
    _pushAi(session, 'Attach a clear photo of your NIN slip or card.');
  }

  Future<void> _onNgPassport(SessionState session, String number) async {
    if (number.trim().length < 5) {
      _pushAi(session, 'Please enter a valid passport number.');
      return;
    }
    session.patchProfile((p) => p.copyWith(passportNumber: number.trim()));
    await _auth.persistProfile(session);
    session.setRegistrationStep(RegistrationChatStep.ngPassportImage);
    _pushAi(session, 'Attach a clear photo of your passport bio page.');
  }

  bool _looksLikeEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

  void _pushAi(SessionState session, String text) {
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          GuideCompanion.general,
          hitl: false,
        ),
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: GuideCompanion.general,
      ),
    );
  }

  void _pushUser(SessionState session, String text) {
    // Why: never echo raw passwords into community transcript.
    final redacted = session.registrationStep == RegistrationChatStep.password
        ? '••••••••'
        : text;
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: redacted,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
  }
}
