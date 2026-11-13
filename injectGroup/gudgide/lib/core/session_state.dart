import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/companion_router.dart';

/// In-memory session for MVP flows (Firestore-backed later per uid).
class SessionState extends ChangeNotifier {
  bool onboardingComplete = false;
  bool vpnLocked = false;
  bool locationGranted = false;
  bool legalAgeConfirmed = false;
  /// True when the user chose under-18 — hard stop for the access gate.
  bool legalAgeRejected = false;
  bool vpnAttestedClear = false;
  Corridor corridor = Corridor.nigeria;
  MigrationPathway? pathway;
  String? readinessStage;
  int identityLevel = 40;
  int banStrikes = 0;
  bool banned = false;
  final List<ChatLine> communityMessages = [];
  final List<String> badges = [];
  int journeyStep = 0;
  String paymentRegion = 'NG'; // NG → Paystack, UK → Stripe
  final List<FeedbackItem> feedback = [];
  final List<ModerationFlag> flags = [];
  final List<String> staffEmails = [];
  bool isAdmin = false;

  bool get canJoinCommunityChat => identityLevel >= 100 && !banned && !vpnLocked;

  /// Location + age + no-VPN attestation — required before intake continues.
  bool get accessGateComplete =>
      locationGranted && legalAgeConfirmed && vpnAttestedClear && !vpnLocked;

  void setVpnLocked(bool value) {
    vpnLocked = value;
    if (value) {
      vpnAttestedClear = false;
    }
    notifyListeners();
  }

  void markLocationGranted() {
    locationGranted = true;
    // Why: gate progress is driven by OnboardingScreen setState. Notifying here
    // rebuilds AppShell’s full welcome image tree on Flutter web and can dispose
    // the EngineFlutterView (permanent white screen at the 18+ step).
  }

  void markLegalAgeConfirmed() {
    legalAgeConfirmed = true;
    legalAgeRejected = false;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void markLegalAgeRejected() {
    legalAgeConfirmed = false;
    legalAgeRejected = true;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void markVpnAttestedClear() {
    if (vpnLocked) return;
    vpnAttestedClear = true;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void completeOnboarding({
    required Corridor corridor,
    required MigrationPathway pathway,
    required String readinessStage,
  }) {
    // Why: never enter the shell without the compliance access gate.
    if (!accessGateComplete) return;
    this.corridor = corridor;
    this.pathway = pathway;
    this.readinessStage = readinessStage;
    onboardingComplete = true;
    paymentRegion = corridor == Corridor.uk ? 'UK' : 'NG';
    notifyListeners();
  }

  void setIdentityLevel(int level) {
    identityLevel = level.clamp(0, 100);
    notifyListeners();
  }

  void addCommunityMessage(ChatLine line) {
    communityMessages.add(line);
    notifyListeners();
  }

  void warnUser(String reason) {
    banStrikes += 1;
    flags.add(ModerationFlag(reason: reason, at: DateTime.now()));
    if (banStrikes >= 2) {
      banned = true;
    }
    notifyListeners();
  }

  void advanceJourney() {
    journeyStep += 1;
    if (journeyStep == 2) badges.add('Documents ready');
    if (journeyStep == 4) badges.add('Pre-departure');
    notifyListeners();
  }

  void submitFeedback(String menu, String note) {
    feedback.add(FeedbackItem(menu: menu, note: note, at: DateTime.now()));
    notifyListeners();
  }

  void inviteStaff(String email) {
    staffEmails.add(email);
    notifyListeners();
  }

  void toggleAdmin() {
    isAdmin = !isAdmin;
    notifyListeners();
  }
}

class ChatLine {
  ChatLine({
    required this.author,
    required this.text,
    required this.corridor,
    required this.at,
    this.fromAi = false,
    this.companion,
  });

  final String author;
  final String text;
  final Corridor corridor;
  final DateTime at;
  final bool fromAi;

  /// Which companion spoke when [fromAi] — null for user / security lines.
  final GuideCompanion? companion;
}

class FeedbackItem {
  FeedbackItem({required this.menu, required this.note, required this.at});
  final String menu;
  final String note;
  final DateTime at;
}

class ModerationFlag {
  ModerationFlag({required this.reason, required this.at});
  final String reason;
  final DateTime at;
}
