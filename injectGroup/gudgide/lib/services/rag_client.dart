import 'package:gudgide/services/moderation.dart';

class RagReply {
  RagReply({
    required this.text,
    required this.citations,
    this.checklist = const [],
    this.hitl = false,
    this.escalationId,
  });

  final String text;
  final List<Map<String, String>> citations;
  final List<String> checklist;
  final bool hitl;
  final String? escalationId;
}

/// Local fallback when Functions are offline — still citation-bound and HITL-aware.
class RagClient {
  static const sources = [
    {
      'title': 'UK visas and immigration',
      'url': 'https://www.gov.uk/browse/visas-immigration',
    },
    {
      'title': 'Register of licensed sponsors (workers)',
      'url':
          'https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers',
    },
    {
      'title': 'Register of student sponsors',
      'url':
          'https://www.gov.uk/government/publications/register-of-licensed-sponsors-students',
    },
  ];

  Future<RagReply> ask(String message) async {
    if (ModerationService.looksLikePersonalAdvice(message)) {
      return RagReply(
        text:
            'I am an AI and cannot give personalised immigration advice. A human adviser will review this. Use official GOV.UK sources below for general facts only.',
        citations: sources.take(2).toList(),
        hitl: true,
        escalationId: 'local-esc-${DateTime.now().millisecondsSinceEpoch}',
      );
    }
    return RagReply(
      text:
          'General factual guidance only (not personal advice). Check your route on GOV.UK, verify sponsor registers, and prepare documents per published rules.',
      checklist: const [
        'Confirm visa route on GOV.UK',
        'Verify sponsor on the official register',
        'Prepare financial evidence per published rules',
      ],
      citations: sources,
    );
  }
}
