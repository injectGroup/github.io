import 'package:gudgide/core/onboarding_actions.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/rag_client.dart';

/// Guide reply carrying proposed onboarding actions (what Gemini would return).
RagReply guideSays(
  String text, {
  List<OnboardingAction> actions = const [],
}) {
  return RagReply(
    text: text,
    citations: const [],
    companion: GuideCompanion.general,
    onboardingActions: actions,
  );
}

OnboardingAction setField(String field, String value) => OnboardingAction(
      type: OnboardingActionType.setField,
      field: field,
      value: value,
    );

OnboardingAction proposes(
  OnboardingActionType type, {
  String? value,
  String? stage,
  String? reason,
}) =>
    OnboardingAction(type: type, value: value, stage: stage, reason: reason);

/// Plays back a fixed sequence of guide turns so widget tests exercise the
/// client's policy gate and stage logic without Vertex.
///
/// Each queued item is a [RagReply] or an [Exception] (thrown to simulate an
/// outage). Auth-outcome narration calls (`authEvent` set) throw
/// [RagUnavailableException] without consuming the queue, so the templated
/// fallbacks run — they are facts, not guide chat.
class ScriptedRagClient extends RagClient {
  ScriptedRagClient(List<Object> turns) : _turns = List.of(turns);

  final List<Object> _turns;

  /// Every onboarding free-text call, in order (message + snapshot sent).
  final contexts = <RagAskContext>[];
  final messages = <String>[];

  int get remainingTurns => _turns.length;

  @override
  Future<RagReply> ask(
    String message, {
    RagAskContext context = const RagAskContext(),
  }) async {
    if (context.authEvent != null) {
      throw const RagUnavailableException('test_auth_narration');
    }
    messages.add(message);
    contexts.add(context);
    if (_turns.isEmpty) {
      throw StateError('ScriptedRagClient: no turn queued for "$message"');
    }
    final next = _turns.removeAt(0);
    if (next is Exception) throw next;
    return next as RagReply;
  }
}
