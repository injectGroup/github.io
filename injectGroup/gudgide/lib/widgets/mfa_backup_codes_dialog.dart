import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Shows one-time MFA backup codes with Copy — call once after issue.
Future<void> showMfaBackupCodesDialog({
  required BuildContext context,
  required AdminMfaBackupCodesIssue issue,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _MfaBackupCodesDialog(issue: issue),
  );
}

class _MfaBackupCodesDialog extends StatelessWidget {
  const _MfaBackupCodesDialog({required this.issue});

  final AdminMfaBackupCodesIssue issue;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: issue.copyBlock));
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup codes copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Save your backup codes'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Each code signs you in once if you lose your authenticator. '
              'Store them offline — we only show them now'
              '${issue.emailed ? ' (and emailed a copy)' : ''}.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SelectableText(
                issue.copyBlock,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontFamily: 'monospace',
                      letterSpacing: 1.2,
                      height: 1.55,
                    ),
              ),
            ),
            if (!issue.emailed) ...[
              const SizedBox(height: 10),
              Text(
                'Email delivery was unavailable — copy these before closing.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => _copy(context),
          icon: const Icon(Icons.copy_outlined, size: 18),
          label: const Text('Copy'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('I saved them'),
        ),
      ],
    );
  }
}
