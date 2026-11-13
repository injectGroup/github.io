import 'package:gudgide/core/inline_notice_manager.dart';

/// Simulated check for phone / NIN / passport (no real external API yet).
enum NumberConfirmPhase { idle, verifying, confirmed, failed }

/// Runs persist, then a short pretend-verify delay, posting results to
/// [InlineNoticeManager] under [slotId].
Future<NumberConfirmPhase> runSimulatedNumberConfirm({
  required String slotId,
  required String subjectLabel,
  required Future<void> Function() persist,
  required bool Function() isMounted,
  InlineNoticeManager? manager,
  Duration verifyDelay = const Duration(milliseconds: 1600),
  void Function(NumberConfirmPhase phase)? onPhase,
}) async {
  final notices = manager ?? InlineNoticeManager.instance;
  onPhase?.call(NumberConfirmPhase.verifying);
  notices.loading(slotId, 'Checking your $subjectLabel…');
  try {
    await persist();
    if (!isMounted()) return NumberConfirmPhase.verifying;
    await Future<void>.delayed(verifyDelay);
    if (!isMounted()) return NumberConfirmPhase.verifying;
    onPhase?.call(NumberConfirmPhase.confirmed);
    notices.success(slotId, '$subjectLabel confirmed');
    return NumberConfirmPhase.confirmed;
  } catch (_) {
    if (isMounted()) {
      onPhase?.call(NumberConfirmPhase.failed);
      notices.error(slotId, 'Couldn’t confirm $subjectLabel');
    }
    return NumberConfirmPhase.failed;
  }
}
