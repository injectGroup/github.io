import 'package:material_ui/material_ui.dart';

/// Asks the member to confirm before this device forgets their account.
///
/// Why: the action clears the saved email and first name that let onboarding
/// greet a returning member, and it cannot be undone from Settings. The copy
/// says plainly that it does not sign them out or touch the account, so nobody
/// expects a shared-device sign-out they did not get.
///
/// Returns true only when the member confirms; dismissing or cancelling is false.
Future<bool> confirmForgetThisDevice(
  BuildContext context, {
  required String email,
}) async {
  final account = email.trim().isEmpty ? 'this account' : email.trim();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: const Text('Forget this device?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This device will stop remembering $account. The saved email '
              'and first name are removed, so the next sign-in starts from '
              'scratch.',
            ),
            const SizedBox(height: 12),
            const Text(
              'You stay signed in for now, and your account and data are not '
              'deleted. To sign out as well, use Sign out.',
            ),
          ],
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
            child: const Text('Forget this device'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
