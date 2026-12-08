import 'package:material_ui/material_ui.dart';
import 'package:gudgide/widgets/app_confirm_tall_sheet.dart';

/// Asks the member to confirm before ending the signed-in session.
///
/// Why: Sign out is one tap from Settings and returns to landing. A short
/// confirm gate stops accidental session loss without changing auth behaviour.
/// Uses the shared tall sheet (same host as document / media upload).
///
/// Returns true only when the member confirms; dismissing or cancelling is false.
Future<bool> confirmSignOut(BuildContext context) {
  return showAppConfirmTallSheet(
    context: context,
    title: 'Sign out?',
    subtitle: 'Confirm before you continue',
    body: Text(
      'Are you sure you want to sign out? You will need to sign in again '
      'to continue on this device.',
      style: Theme.of(context).textTheme.bodyLarge,
    ),
    confirmLabel: 'Sign out',
    destructive: true,
  );
}
