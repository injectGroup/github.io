import 'package:material_ui/material_ui.dart';

/// Asks the member to confirm before ending the signed-in session.
///
/// Why: Sign out is one tap from Settings and returns to landing. A short
/// confirm gate stops accidental session loss without changing auth behaviour.
///
/// Returns true only when the member confirms; dismissing or cancelling is false.
Future<bool> confirmSignOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Are you sure you want to sign out? You will need to sign in again '
          'to continue on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            child: const Text('Sign out'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
