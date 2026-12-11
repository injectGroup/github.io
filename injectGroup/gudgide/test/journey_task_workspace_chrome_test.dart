import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regression lock: Journey task sheet must not reintroduce static why/learn chrome.
void main() {
  test('task workspace sheet has no static why/learn chrome', () {
    final file = File('lib/features/journey/task_workspace_sheet.dart');
    expect(file.existsSync(), isTrue);
    final source = file.readAsStringSync();

    expect(
      source.contains("'Why it matters'"),
      isFalse,
      reason: 'Static Why it matters heading must not return',
    );
    expect(
      source.contains('"Why it matters"'),
      isFalse,
      reason: 'Static Why it matters heading must not return',
    );
    expect(
      source.contains("'Why we ask'"),
      isFalse,
      reason: 'Static Why we ask heading must not return',
    );
    expect(
      source.contains('"Why we ask"'),
      isFalse,
      reason: 'Static Why we ask heading must not return',
    );
    expect(
      source.contains('whyItMatters'),
      isFalse,
      reason: 'Journey whyItMatters must stay deleted from the task sheet',
    );
    expect(
      source.contains('A rough answer is fine'),
      isFalse,
      reason: 'Catch-up privacy blurb must not return under the nav',
    );
    expect(
      source.contains('journeyTaskWhy'),
      isFalse,
      reason: 'RAG must not be passed a journeyTaskWhy from the sheet',
    );
    expect(
      source.contains('def.learnBody!'),
      isFalse,
      reason: 'learnBody must not be rendered as sheet Text',
    );
    expect(
      RegExp(r'if\s*\(\s*def\.learnBody').hasMatch(source),
      isFalse,
      reason: 'learnBody must not gate sheet chrome widgets',
    );
    expect(
      source.contains('journeyHitlHonestyBanner'),
      isFalse,
      reason: 'HITL honesty banner helper must stay out of the task sheet',
    );
    expect(
      source.contains('Check the official source before you pay fees'),
      isFalse,
      reason: 'Official-source fee disclaimer must not appear in Journey process UI',
    );
    expect(
      source.contains('scrubJourneyAiAuditFeedback'),
      isTrue,
      reason: 'AI verification must scrub GOV.UK payment disclaimer boilerplate',
    );
    expect(
      source.contains('journey_hitl_honesty'),
      isFalse,
      reason: 'Per-step HITL honesty module must not be wired into the sheet',
    );
    expect(
      source.contains('_openingHonestyKind'),
      isFalse,
      reason: 'Opening honesty lines must not return as sheet chrome',
    );
    expect(
      source.contains("'Progress'"),
      isTrue,
      reason: 'Progress strip must remain in the why slot',
    );
    expect(
      RegExp(
        r"'Progress'[\s\S]{0,200}GudGideChromeText\.(sectionTitle|description)",
      ).hasMatch(source),
      isFalse,
      reason: 'Progress is actionable — must not use muted chrome text',
    );
    expect(
      source.contains('_kJourneyBotShape'),
      isTrue,
      reason: 'Journey companion must hardcode Agency bot shape',
    );
    expect(
      source.contains('BotShape.circle'),
      isTrue,
      reason: 'Journey companion must use Agency circle bot',
    );
    expect(
      source.contains("'Mark as read'"),
      isFalse,
      reason: 'Learn must not use always-on Mark as read primary',
    );
    expect(
      source.contains("'Finish briefing'"),
      isTrue,
      reason: 'Learn escape CTA Finish briefing must remain',
    );
    expect(
      source.contains('_confirmFinishBriefing'),
      isTrue,
      reason: 'Finish briefing must use a confirm dialog',
    );
    expect(
      source.contains('_completeLearnTask'),
      isTrue,
      reason: 'Learn stageComplete must auto-complete via shared helper',
    );
    expect(
      source.contains('_learnCompletedThisOpen'),
      isTrue,
      reason: 'Learn verify must stay in-sheet and track exit for Journey',
    );
    expect(
      source.contains('_submissionCompletedThisOpen'),
      isTrue,
      reason: 'Submit/calculator must stay in-sheet and track exit for Journey',
    );
    expect(
      source.contains('_revealSubmissionForm'),
      isTrue,
      reason: 'Draft panel expands only after the member taps Draft',
    );
    expect(
      source.contains('_draftLinkVisible'),
      isTrue,
      reason: 'Draft link is always available on submit-like steps',
    );
    expect(
      source.contains('bool get _draftLinkVisible => _hasSubmissionForm'),
      isTrue,
      reason: 'Draft must not be gated on existing content',
    );
    expect(
      source.contains("'Draft'"),
      isTrue,
      reason: 'Permanent Draft action must sit next to Report this reply',
    );
    expect(
      source.contains("'Hide draft'"),
      isTrue,
      reason: 'Expanded Draft must be collapsible',
    );
    expect(
      source.contains('_markCompanionProcessReady'),
      isTrue,
      reason: 'Companion ready must unlock Submit via shared helper',
    );
    expect(
      source.contains('_scrollSubmissionFormIntoView'),
      isTrue,
      reason: 'Expanded Draft must scroll into view on tap',
    );
    expect(
      source.contains('_submissionFormKey'),
      isTrue,
      reason: 'Expanded Draft lives under the anchor companion message',
    );
    expect(
      source.contains('_toggleDraftExpanded'),
      isTrue,
      reason: 'Draft is opt-in expand under the message',
    );
    expect(
      source.contains('maxHeight: MediaQuery.sizeOf(context).height * 0.42'),
      isFalse,
      reason: 'Must not pin Notes sticky above Reply here',
    );
    expect(
      source.contains("'Step complete'"),
      isTrue,
      reason: 'Verified submit/calculator must show a grayed-out done CTA',
    );
    expect(
      source.contains('_handoffDraftToWorkspaceNotes'),
      isTrue,
      reason: 'Saved drafts must hand off a copy to Workspace Notes',
    );
    final learnCompleteMatch = RegExp(
      r'Future<void> _completeLearnTask\(\) async \{[\s\S]*?\n  \}',
    ).firstMatch(source);
    expect(
      learnCompleteMatch,
      isNotNull,
      reason: '_completeLearnTask body must be findable',
    );
    final learnCompleteBody = learnCompleteMatch!.group(0)!;
    expect(
      learnCompleteBody.contains('_learnCompletedThisOpen = true'),
      isTrue,
      reason: 'Learn complete must stay open and mark _learnCompletedThisOpen',
    );
    expect(
      learnCompleteBody.contains('Navigator.of(context).pop'),
      isFalse,
      reason: 'Learn complete must not Navigator.pop after verify',
    );
    final onPrimaryMatch = RegExp(
      r'Future<void> _onPrimary\(\) async \{[\s\S]*?\n  \}',
    ).firstMatch(source);
    expect(
      onPrimaryMatch,
      isNotNull,
      reason: '_onPrimary body must be findable',
    );
    final onPrimaryBody = onPrimaryMatch!.group(0)!;
    expect(
      onPrimaryBody.contains('_submissionCompletedThisOpen = true'),
      isTrue,
      reason: 'Submit/calculator must stay open and mark completion this open',
    );
    expect(
      onPrimaryBody.contains(
        'widget.task.status == JourneyTaskStatus.verified',
      ),
      isTrue,
      reason:
          'Step complete / list checkmark only after verified — not needsRevision …',
    );
    expect(
      onPrimaryBody.contains("length < 12"),
      isTrue,
      reason: 'Thin submitText answers must be blocked before cloud audit',
    );
    expect(
      RegExp(
        r'submitTask\([\s\S]*?Navigator\.of\(context\)\.pop\(true\)',
      ).hasMatch(onPrimaryBody),
      isFalse,
      reason: 'Submit/calculator must not Navigator.pop after submitTask',
    );
    expect(
      source.contains('useSafeArea: true'),
      isTrue,
      reason:
          'Modal must keep top safe area — Flutter 3.50+ strips padding.top when useSafeArea is false',
    );
    expect(
      source.contains('ScrollRevealHeaderBody'),
      isTrue,
      reason: 'Back/Close must use scroll-reveal (not a permanently pinned header)',
    );
    expect(
      RegExp(
        r'ScrollRevealHeaderBody\([\s\S]*?header:\s*sheetHeader',
      ).hasMatch(source),
      isTrue,
      reason: 'In-flow AppSheetHeader must live inside ScrollRevealHeaderBody',
    );
    expect(
      source.contains("'How long did this stage take you?'"),
      isFalse,
      reason: 'Catch-up nav must use def.title, not a generic question',
    );
    expect(
      RegExp(r'title:\s*def\.title').hasMatch(source),
      isTrue,
      reason: 'AppSheetHeader title must stay the real step/subprocess name',
    );
    expect(
      source.contains("'Catch up · rough timeline'"),
      isFalse,
      reason: 'Catch-up jargon must not return as the header subtitle',
    );
    expect(
      source.contains("'Journey · Learn'"),
      isTrue,
      reason: 'Header subtitle stays the kind label for every step',
    );
    expect(
      source.contains('reply.stageComplete'),
      isTrue,
      reason: 'Learn auto-complete must key off companion stageComplete',
    );
    expect(
      source.contains("'Briefing complete'"),
      isTrue,
      reason: 'Verified learn briefing must show a grayed-out done CTA',
    );
    expect(
      source.contains('_learnFinalised'),
      isTrue,
      reason: 'Finish briefing must be gated on verified status',
    );
    expect(
      RegExp(
        r'reply\.stageComplete[\s\S]{0,120}!reply\.reopenBriefing[\s\S]{0,80}!_learnFinalised',
      ).hasMatch(source),
      isTrue,
      reason: 'Chat must not auto re-verify a finished briefing',
    );
    expect(
      source.contains('reply.reopenBriefing'),
      isTrue,
      reason: 'Only the companion reopenBriefing flag may unlock a re-finish',
    );
    expect(
      source.contains('_companionProcessReady'),
      isTrue,
      reason: 'Submit CTA must track companion process readiness',
    );
    expect(
      source.contains('!_companionProcessReady'),
      isTrue,
      reason: 'Filled primary CTA must stay disabled until companion ready',
    );
    expect(
      source.contains('journeyFormDraft:'),
      isTrue,
      reason: 'Companion asks must send live Your answer / Notes draft',
    );
    expect(
      source.contains('saveSubmissionDraft'),
      isTrue,
      reason: 'Form typing must persist without submit so exit cannot erase it',
    );
    expect(
      source.contains('ComposerDraftStore.keyJourneyReply'),
      isTrue,
      reason: 'Reply here composer draft must survive sheet close / app exit',
    );
    expect(
      source.contains('_flushInputDrafts'),
      isTrue,
      reason: 'Dispose and lifecycle must flush unfinished form + reply drafts',
    );
    expect(
      source.contains('_applyAutofillFromCompanion'),
      isTrue,
      reason: 'Companion autofill must apply even when the form already has text',
    );
    expect(
      source.contains('companionSalvageDraftFromClaimText'),
      isTrue,
      reason: 'Empty Draft must heal from prior claim prose on reopen',
    );
    expect(
      RegExp(
        r'if \(_revealSubmissionForm\)\s*KeyedSubtree\([\s\S]*?_inputSection',
      ).hasMatch(source) &&
          source.contains('// Why: hide until ready; then show after chat'),
      isFalse,
      reason: 'Must not auto-reveal an end-of-scroll Your answer card',
    );
    expect(
      RegExp(
        r'if\s*\(\s*_text\.text\.trim\(\)\.isEmpty\s*\)\s*\{\s*_text\.text\s*=',
      ).hasMatch(source),
      isFalse,
      reason: 'Must not gate autofill on an empty form only',
    );
    expect(
      source.contains('AppSectionCard'),
      isTrue,
      reason: 'Submission fields must sit in AppSectionCard distinct from chat',
    );
    expect(
      source.contains('Your answer for this step') ||
          source.contains('_submissionSectionTitle'),
      isTrue,
      reason: 'Submission section title must distinguish form from Reply here',
    );
    expect(
      source.contains(
        'keep Submit under the draft fields, away from Reply here',
      ),
      isTrue,
      reason: 'Submit for a check must sit under the draft, not the reply bar',
    );
    expect(
      RegExp(
        r'if \(_companionOpen\)\s*Padding\(\s*padding:\s*EdgeInsets\.fromLTRB\([\s\S]*?child:\s*_companionComposer\(\),\s*\),',
      ).hasMatch(source),
      isTrue,
      reason: 'Pinned keyboard bar must be Reply here (+ attach) only (no Submit CTA)',
    );
    expect(
      source.contains('_attachDocumentFromComposer'),
      isTrue,
      reason: 'Reply here must expose attach → Documents without leaving chat',
    );
    expect(
      source.contains('GudgideIcon.attachment'),
      isTrue,
      reason: 'Composer attach control uses the attachment icon',
    );
    expect(
      source.contains('JourneyChatDocumentAttach'),
      isTrue,
      reason: 'Composer attach must reuse Documents vault upload helper',
    );
    final attachSource = File(
      'lib/features/journey/journey_chat_document_attach.dart',
    ).readAsStringSync();
    expect(
      attachSource.contains('WorkspaceDocumentPickers.promptDestination'),
      isTrue,
      reason: 'Chat attach must pick Documents category before upload',
    );
    expect(
      RegExp(r'final mapped = resolveCatalogItemForJourneyTask').hasMatch(
        attachSource,
      ),
      isFalse,
      reason: 'Must not auto-skip destination picker for mapped Journey tasks',
    );
    expect(
      source.contains('enabled: canSend'),
      isFalse,
      reason:
          'Reply here must stay editable; only Send is gated by canSend',
    );
    expect(
      source.contains('_companionFocus'),
      isTrue,
      reason: 'Composer keeps a FocusNode so typing can resume after AI turns',
    );
    expect(
      source.contains('kJourneyFormUpdateMessage'),
      isTrue,
      reason: 'Idle form edits must notify the companion host',
    );
  });
}
