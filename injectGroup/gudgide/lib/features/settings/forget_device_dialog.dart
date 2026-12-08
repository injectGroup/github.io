import 'package:material_ui/material_ui.dart';
import 'package:gudgide/widgets/app_confirm_tall_sheet.dart';

/// Asks the member to confirm before this device forgets their account.
///
/// Why: the action clears the saved email and first name that let onboarding
/// greet a returning member, and it cannot be undone from Settings. The copy
/// says plainly that it does not sign them out or touch the account, so nobody
/// expects a shared-device sign-out they did not get. Uses the shared tall
/// sheet (same host as document / media upload and sign-out).
///
/// Returns true only when the member confirms; dismissing or cancelling is false.
Future<bool> confirmForgetThisDevice(
  BuildContext context, {
  required String email,
}) {
  final account = email.trim().isEmpty ? 'this account' : email.trim();
  final textTheme = Theme.of(context).textTheme;
  return showAppConfirmTallSheet(
    context: context,
    title: 'Forget this device?',
    subtitle: 'Confirm before you continue',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'This device will stop remembering $account. The saved email '
          'and first name are removed, so the next sign-in starts from '
          'scratch.',
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        Text(
          'You stay signed in for now, and your account and data are not '
          'deleted. To sign out as well, use Sign out.',
          style: textTheme.bodyLarge,
        ),
      ],
    ),
    confirmLabel: 'Forget this device',
    destructive: true,
  );
}
