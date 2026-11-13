import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';

/// Full-screen menu feedback (replaces modal bottom sheet).
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({
    super.key,
    required this.session,
    required this.menu,
  });

  final SessionState session;
  final String menu;

  static Future<void> open(
    BuildContext context,
    SessionState session,
    String menu,
  ) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FeedbackScreen(session: session, menu: menu),
      ),
    );
  }

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final note = _controller.text.trim();
    if (note.isEmpty) return;
    widget.session.submitFeedback(widget.menu, note);
    // Why: capture messenger before pop — this route's context is disposed after.
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Feedback submitted')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Feedback · ${widget.menu}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tell us what works and what does not. Feedback appears on the customer service dashboard.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    hintText: 'Your feedback',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submit,
                child: const Text('Submit'),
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
  String menu,
) {
  return FeedbackScreen.open(context, session, menu);
}
