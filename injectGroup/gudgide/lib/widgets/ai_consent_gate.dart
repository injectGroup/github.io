import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/services/rag_client.dart';

/// Ensures the member has agreed to the current AI usage terms before a guide
/// call. Shows Agree / Don't agree when onboarding (or launch Login) skipped it.
///
/// Why: Apple 5.1.2(i) needs an explicit yes before personal data goes to a
/// third-party AI. [RagClient.ask] still hard-gates; this is the clear UI path
/// for Chat / Journey / Workspace so members are not stuck typing "I agree".
Future<bool> ensureAiConsent({
  required BuildContext context,
  RagClient? rag,
}) async {
  final client = rag ?? RagClient();
  if (await client.aiConsentGranted()) return true;
  if (!context.mounted) return false;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _AiConsentGateDialog(rag: client),
  );
  return result == true;
}

class _AiConsentGateDialog extends StatefulWidget {
  const _AiConsentGateDialog({required this.rag});

  final RagClient rag;

  @override
  State<_AiConsentGateDialog> createState() => _AiConsentGateDialogState();
}

class _AiConsentGateDialogState extends State<_AiConsentGateDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _answer({required bool granted}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.rag.setAiConsent(granted: granted);
      if (!mounted) return;
      Navigator.of(context).pop(granted);
    } catch (e) {
      debugPrint('ai_consent_gate_save_failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'I couldn’t save your choice just now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('AI guide permission'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AiConsentCopy.onboardingPrompt),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => _answer(granted: false),
          child: const Text('I don’t agree'),
        ),
        FilledButton(
          onPressed: _busy ? null : () => _answer(granted: true),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('I agree'),
        ),
      ],
    );
  }
}
