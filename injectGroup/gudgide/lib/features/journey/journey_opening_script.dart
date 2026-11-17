import 'package:gudgide/features/journey/journey_models.dart';

/// Local (zero Vertex) opening beats for a Journey task companion thread.
///
/// Why: catalogue [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody] are
/// script + RAG fuel — never sheet chrome. Structure is always:
/// welcome → scope → reply trigger.
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
  required String primaryLabel,
}) {
  final title = isBackfill ? 'catching up on this stage' : def.title.trim();
  final welcome = title.isEmpty
      ? 'Welcome to this Journey step.'
      : 'Welcome to $title.';

  final scope = _scopeBeat(def);
  final trigger = _replyTrigger(
    def: def,
    isBackfill: isBackfill,
    primaryLabel: primaryLabel,
  );
  return [welcome, scope, trigger];
}

String _scopeBeat(JourneyTaskDef def) {
  final why = def.whyItMatters.trim();
  final body = def.learnBody?.trim() ?? '';
  final buffer = StringBuffer('In this step we will ');
  if (why.isEmpty && body.isEmpty) {
    buffer.write('work through what you need for this Journey process.');
    return buffer.toString();
  }
  if (why.isNotEmpty) {
    // Why: lead with purpose; keep catalogue wording intact after the stem.
    final lead = why[0].toLowerCase() + why.substring(1);
    buffer.write(lead);
    if (!why.endsWith('.') && !why.endsWith('!') && !why.endsWith('?')) {
      buffer.write('.');
    }
  } else {
    buffer.write('cover the details for this process.');
  }
  if (body.isNotEmpty) {
    buffer.write(' ');
    buffer.write(body);
    if (!body.endsWith('.') && !body.endsWith('!') && !body.endsWith('?')) {
      buffer.write('.');
    }
  }
  return buffer.toString();
}

String _replyTrigger({
  required JourneyTaskDef def,
  required bool isBackfill,
  required String primaryLabel,
}) {
  if (isBackfill) {
    return 'About how long did this stage take you — weeks or months is fine? '
        'Reply here, then tap $primaryLabel when you are ready.';
  }
  // Why: credential audits continue facts already shared in overview.
  if (def.id == 's1-workers-credential-audit') {
    return 'I will use what you already shared earlier in this Journey and only '
        'ask what is still missing for qualifications and salary. '
        'What is your highest qualification, and roughly what salary are you '
        'targeting? Reply here to begin.';
  }
  switch (def.kind) {
    case JourneyTaskKind.learn:
      return 'Do you have any questions about this step, or are you ready to '
          'continue? Reply here — when you are done, tap $primaryLabel.';
    case JourneyTaskKind.submitText:
      return 'What is your answer for this step? Reply here with the details, '
          'then tap $primaryLabel when you are ready for a check.';
    case JourneyTaskKind.submitFile:
      return 'Please upload the file for this step (or describe what you will '
          'attach), and reply here with any notes. Then tap $primaryLabel.';
    case JourneyTaskKind.calculator:
      return 'Which option fits you best for this step, and do you want to add '
          'any notes? Reply here, then tap $primaryLabel when you are ready.';
    case JourneyTaskKind.advisorCheckpoint:
      return 'Are you ready to book a human advisor for this checkpoint? '
          'Reply here, then tap $primaryLabel when you want to continue.';
  }
}
