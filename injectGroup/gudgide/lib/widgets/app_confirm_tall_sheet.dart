import 'package:material_ui/material_ui.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/app_tall_sheet.dart';

/// Near-full-height confirm sheet (same host as document / media upload).
///
/// Why: Settings destructive gates (sign-out, forget device) used small
/// [AlertDialog]s while Workspace and security already use [showAppTallSheet].
/// One confirm chrome keeps important actions consistent on phone and web.
///
/// Returns true only when the member taps confirm; Cancel, Back/Close, or
/// barrier dismiss is false.
Future<bool> showAppConfirmTallSheet({
  required BuildContext context,
  required String title,
  String? subtitle,
  required Widget body,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final confirmed = await showAppTallSheet<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: title,
            subtitle: subtitle,
            onBack: () => Navigator.of(ctx).pop(false),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [body],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(cancelLabel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: destructive
                          ? FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                              foregroundColor: scheme.onError,
                            )
                          : null,
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
