import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';

Future<void> showMenuFeedback(
  BuildContext context,
  SessionState session,
  String menu,
) async {
  final controller = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Feedback · $menu', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Tell us what works and what does not. Feedback appears on the customer service dashboard.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Your feedback'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                final note = controller.text.trim();
                if (note.isEmpty) return;
                session.submitFeedback(menu, note);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Feedback submitted')),
                );
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      );
    },
  );
}
