import 'package:gudgide/core/feedback_category.dart';

/// Marker the Journey-end feedback coach puts before the first-person note.
const kJourneyEndFeedbackDraftMarker = 'FEEDBACK_DRAFT:';

/// Marker for the suggested [FeedbackCategory] code.
const kJourneyEndFeedbackCategoryMarker = 'FEEDBACK_CATEGORY:';

/// Opening line shown locally before any model call.
const kJourneyEndFeedbackWelcome =
    'You finished the Journey path — well done. Want to tell me how it felt? '
    'Share a few thoughts (what helped, what was rough, or an idea), and I will '
    'draft a short note for the Feedback team. You can edit it before sending.';

/// Coach preamble wrapped into each ragChat ask (workspace surface).
///
/// Why: v1 avoids a new Cloud Function surface; the model must still emit
/// stable markers the client can parse into an editable draft.
const kJourneyEndFeedbackCoachPreamble = '''
You are the gudgide Journey feedback coach. The member just finished (or is finishing) the Journey path.
Chat briefly and warmly in British English about their experience with the app Journey — not immigration advice.
Ask at most one short follow-up at a time. Prefer 1 emoji max.

When you have enough to write a useful product note (or they ask you to draft / write / submit feedback):
1) Reply with a short conversational sentence (e.g. that a draft is ready for them to edit).
2) Then on its own lines emit EXACTLY:
$kJourneyEndFeedbackDraftMarker
<first-person plain text, max ~1200 chars, suitable for the in-app Feedback inbox>
$kJourneyEndFeedbackCategoryMarker <one of: praise, general, feature, bug, complaint>

Rules for the draft:
- Write as the member ("I …"), not as the coach.
- Focus on the product Journey experience (clarity, companion, stages, bugs, praise, ideas).
- No passwords, ID numbers, or full addresses.
- Do not claim you already submitted anything — the app submits only after they confirm.
- If they only want to chat and are not ready, omit both markers.
''';

/// Parsed model reply for the Journey-end feedback sheet.
class JourneyEndFeedbackParseResult {
  const JourneyEndFeedbackParseResult({
    required this.chatText,
    this.draft,
    this.category,
  });

  /// Model prose with draft/category marker blocks removed.
  final String chatText;

  /// First-person note ready for the Feedback form, when present.
  final String? draft;

  /// Suggested category from the model, when present and valid.
  final FeedbackCategory? category;
}

/// Strips coach markers and returns chat copy + optional draft/category.
JourneyEndFeedbackParseResult parseJourneyEndFeedbackDraft(String reply) {
  final raw = reply.trim();
  if (raw.isEmpty) {
    return const JourneyEndFeedbackParseResult(chatText: '');
  }

  final draftIdx = raw.toUpperCase().indexOf(kJourneyEndFeedbackDraftMarker);
  if (draftIdx < 0) {
    return JourneyEndFeedbackParseResult(chatText: raw);
  }

  final chatText = raw.substring(0, draftIdx).trim();
  var afterDraft = raw
      .substring(draftIdx + kJourneyEndFeedbackDraftMarker.length)
      .trimLeft();

  FeedbackCategory? category;
  final categoryIdx =
      afterDraft.toUpperCase().indexOf(kJourneyEndFeedbackCategoryMarker);
  String draftBody;
  if (categoryIdx >= 0) {
    draftBody = afterDraft.substring(0, categoryIdx).trim();
    final afterCategory = afterDraft
        .substring(categoryIdx + kJourneyEndFeedbackCategoryMarker.length)
        .trim();
    final code = afterCategory.split(RegExp(r'\s+')).firstWhere(
          (part) => part.isNotEmpty,
          orElse: () => '',
        );
    category = FeedbackCategory.tryParse(code.replaceAll(RegExp(r'[^a-zA-Z_]'), ''));
  } else {
    draftBody = afterDraft.trim();
  }

  // Why: models sometimes wrap the draft in quotes or fences.
  draftBody = draftBody
      .replaceAll(RegExp(r'^```(?:text|markdown)?\s*', multiLine: false), '')
      .replaceAll(RegExp(r'\s*```$'), '')
      .replaceAll(RegExp(r'^["“]|["”]$'), '')
      .trim();

  if (draftBody.isEmpty) {
    return JourneyEndFeedbackParseResult(
      chatText: chatText.isEmpty ? raw : chatText,
    );
  }

  return JourneyEndFeedbackParseResult(
    chatText: chatText.isEmpty
        ? 'Here is a draft for the Feedback team — edit anything before you send.'
        : chatText,
    draft: draftBody,
    category: category,
  );
}

/// Builds the message sent to ragChat (preamble + member line).
String wrapJourneyEndFeedbackAsk(String memberMessage) {
  final trimmed = memberMessage.trim();
  return '$kJourneyEndFeedbackCoachPreamble\n\nMember message:\n$trimmed';
}
