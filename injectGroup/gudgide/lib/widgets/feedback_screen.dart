import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/feedback_service.dart';

/// Full-screen menu feedback / email-operators (replaces modal + mailto).
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({
    super.key,
    required this.session,
    required this.menu,
    this.kind = 'feedback',
    this.feedbackService,
  });

  final SessionState session;
  final String menu;

  /// `feedback` or `email_operators`.
  final String kind;
  final FeedbackService? feedbackService;

  static Future<void> open(
    BuildContext context,
    SessionState session,
    String menu, {
    String kind = 'feedback',
    FeedbackService? feedbackService,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FeedbackScreen(
          session: session,
          menu: menu,
          kind: kind,
          feedbackService: feedbackService,
        ),
      ),
    );
  }

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _controller = TextEditingController();
  late final FeedbackService _feedback =
      widget.feedbackService ?? FeedbackService();
  bool _busy = false;

  bool get _isOperators => widget.kind == 'email_operators';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final note = _controller.text.trim();
    if (note.isEmpty || _busy) return;
    setState(() => _busy = true);
    final result = await _feedback.submit(
      session: widget.session,
      menu: widget.menu,
      note: note,
      kind: widget.kind,
    );
    if (!mounted) return;
    // Why: capture messenger before pop — this route's context is disposed after.
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    final okCopy = _isOperators
        ? 'Message sent — thank you'
        : 'Feedback sent — thank you';
    final failCopy = result.localOnly
        ? (result.message ??
            'Saved on this device only — team email may retry later')
        : (result.message ?? 'Could not submit. Try again.');
    messenger.showSnackBar(
      SnackBar(content: Text(result.ok ? okCopy : failCopy)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isOperators ? 'Email operators' : 'Feedback · ${widget.menu}',
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isOperators
                    ? 'Write your message for the operators team.'
                    : 'Tell us what works and what does not, and share your ideas with us.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: null,
                  expands: true,
                  enabled: !_busy,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    hintText: _isOperators
                        ? 'Your message to operators'
                        : 'Your feedback',
                    border: const OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Sending…' : 'Submit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the feedback screen for a menu area.
Future<void> showMenuFeedback(
  BuildContext context,
  SessionState session,
  String menu, {
  String kind = 'feedback',
}) {
  return FeedbackScreen.open(context, session, menu, kind: kind);
}
