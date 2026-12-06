import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_nav_catalog.dart';
import 'package:gudgide/core/app_nav_catalog.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/help/help_support_screen.dart';
import 'package:gudgide/features/help/rights_hub_screen.dart';
import 'package:gudgide/features/help/rights_request_screen.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/share_dossier_sheet.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/features/notifications/notifications_screen.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/features/workspace/workspace_focus.dart';
import 'package:gudgide/features/workspace/workspace_notes_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Shell-owned navigator for Help rows and AI `appActions` chips.
///
/// Why: Help is often a pushed route above the shell — expose [active] like
/// [CoachTourController] so deep links still work without an InheritedWidget.
class AppNavController {
  AppNavController({
    required this.session,
    required this.themeController,
    required this.onSelectTab,
  }) {
    active = this;
  }

  /// Latest shell controller (Help / AI chips when Scope is not an ancestor).
  static AppNavController? active;

  final SessionState session;
  final ThemeController themeController;
  final ValueChanged<int> onSelectTab;

  void dispose() {
    if (identical(active, this)) active = null;
  }

  /// Switch tab and/or open the pushed surface for [targetId].
  ///
  /// [calendarDay] / [documentId] refine Workspace landings from notification
  /// taps so Calendar opens the reminder's day and Documents can target a row.
  Future<void> open(
    BuildContext context,
    String targetId, {
    DateTime? calendarDay,
    String? documentId,
  }) async {
    // Why: Admin deep links are staff-only and not in the member Help catalog.
    if (targetId.startsWith('admin.')) {
      final nav = Navigator.of(context, rootNavigator: false);
      final shellContext = nav.context;
      nav.popUntil((route) => route.isFirst);
      if (!session.isAdmin) {
        if (shellContext.mounted) {
          TopNoticeMessenger.of(shellContext).showSnackBar(
            const SnackBar(
              content: Text('Enable Staff / admin in Settings first.'),
            ),
          );
        }
        return;
      }
      // Admin is always the last shell tab when visible.
      onSelectTab(5);
      final resolved = AdminNavCatalog.resolveDeepLink(
        targetId,
        privileges: session.adminPrivileges,
        isSuperAdmin: session.roles.contains('superAdmin'),
      );
      if (resolved.notice != null && shellContext.mounted) {
        TopNoticeMessenger.of(shellContext).showSnackBar(
          SnackBar(content: Text(resolved.notice!)),
        );
      }
      AdminFocus.requestDeepLink(resolved.link);
      return;
    }

    final entry = AppNavCatalog.byId(targetId);
    if (entry == null) {
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unknown place: $targetId')),
        );
      }
      return;
    }

    // Why: Help/Settings/Notifications sit above the shell — pop to root so
    // the tab is visible. Use the Navigator's own context after pop; the
    // caller's route (e.g. inbox) is disposed and would cancel deep links.
    final nav = Navigator.of(context, rootNavigator: false);
    final shellContext = nav.context;
    nav.popUntil((route) => route.isFirst);

    if (entry.tabIndex != null) {
      onSelectTab(entry.tabIndex!);
    }

    // Why: rescue / calendar / day-chat live on the Calendar section — a bare
    // Workspace tab switch left members on Goals/Notes/Documents.
    if (targetId == 'workspace.rescue' ||
        targetId == 'workspace.calendar' ||
        targetId == 'workspace.home' ||
        targetId == 'workspace.day_chat') {
      WorkspaceFocus.request(
        WorkspaceSection.calendar,
        calendarDay: calendarDay,
      );
    }

    // Let IndexedStack paint the tab before pushing a secondary route.
    await Future<void>.delayed(Duration.zero);
    if (!shellContext.mounted) return;

    switch (entry.open) {
      case AppNavOpen.tabOnly:
        break;
      case AppNavOpen.settings:
        await SettingsScreen.open(
          shellContext,
          session: session,
          themeController: themeController,
        );
      case AppNavOpen.plan:
        await PlanScreen.open(shellContext, session);
      case AppNavOpen.help:
        await HelpSupportScreen.open(shellContext, session);
      case AppNavOpen.playerCard:
        await PlayerCardSheet.open(shellContext, session: session);
      case AppNavOpen.notes:
        await WorkspaceNotesScreen.open(
          shellContext,
          service: WorkspaceService(),
        );
      case AppNavOpen.documents:
        WorkspaceFocus.request(
          WorkspaceSection.documents,
          documentId: documentId,
        );
        onSelectTab(3);
      case AppNavOpen.goals:
        WorkspaceFocus.request(WorkspaceSection.goals);
        onSelectTab(3);
      case AppNavOpen.legalTerms:
        await LegalDocumentScreen.open(shellContext, LegalDocKind.terms);
      case AppNavOpen.legalProtection:
        await LegalDocumentScreen.open(
          shellContext,
          LegalDocKind.customerProtection,
        );
      case AppNavOpen.legalPrivacy:
        await LegalDocumentScreen.open(shellContext, LegalDocKind.privacy);
      case AppNavOpen.legalCommunityRules:
        await LegalDocumentScreen.open(
          shellContext,
          LegalDocKind.communityRules,
        );
      case AppNavOpen.rightsHub:
        await RightsHubScreen.open(shellContext, session);
      case AppNavOpen.rightsRequest:
        await RightsRequestScreen.open(shellContext, session);
      case AppNavOpen.tour:
        startCoachTourFromHelp(shellContext);
      case AppNavOpen.shareDossier:
        final progress = session.journey ??
            JourneyProgress(
              pathway: session.pathway,
              corridor: session.corridor,
              readinessStage: session.readinessStage,
            );
        await ShareDossierSheet.open(
          shellContext,
          session: session,
          progress: progress,
        );
      case AppNavOpen.notifications:
        await NotificationsScreen.open(shellContext);
    }
  }
}

/// Provides [AppNavController] to the shell tree.
class AppNavScope extends InheritedWidget {
  const AppNavScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AppNavController controller;

  static AppNavController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppNavScope>()?.controller;
  }

  static AppNavController of(BuildContext context) {
    final c = maybeOf(context) ?? AppNavController.active;
    assert(c != null, 'AppNavScope / AppNavController.active not found');
    return c!;
  }

  @override
  bool updateShouldNotify(AppNavScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Opens a catalog target from Help or AI chips.
Future<void> openAppNavTarget(
  BuildContext context,
  String targetId, {
  DateTime? calendarDay,
  String? documentId,
}) {
  final nav = AppNavScope.maybeOf(context) ?? AppNavController.active;
  if (nav == null) {
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Navigation is not ready yet.')),
    );
    return Future.value();
  }
  return nav.open(
    context,
    targetId,
    calendarDay: calendarDay,
    documentId: documentId,
  );
}
