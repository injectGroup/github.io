import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_plan.dart';
import 'package:gudgide/features/workspace/workspace_document_refine_screen.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';

/// Coached multi-step capture: brief → per-step guide + action → refine → assign.
///
/// Why: native multi-page scanners cannot show “now flip for Back” mid-session.
/// Sequential steps with clear prompts keep Front/Back and passport order honest.
abstract final class WorkspaceDocumentGuidedCapture {
  /// Runs [plan] with [kind]. Returns assignments for each completed step.
  ///
  /// Cancelling any step aborts the whole run (no partial return) so callers
  /// do not save half a dual-sided card by accident.
  static Future<List<WorkspaceScanAssignment>?> run(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required DocumentCapturePlan plan,
  }) async {
    if (plan.steps.isEmpty) return null;

    if (!plan.isMultiStep) {
      return _runSingle(context, kind: kind, plan: plan);
    }

    final briefOk = await _showPreBrief(context, plan: plan);
    if (briefOk != true || !context.mounted) return null;

    // Why: Scan with a known page count can capture the whole sequence in one
    // VisionKit/ML Kit session after the brief — faster for long passports.
    // Front/Back (2 steps) stays sequential so the flip prompt is unavoidable.
    final preferNativeBatch = kind == WorkspaceDocCaptureKind.scan &&
        plan.stepCount > 2 &&
        WorkspaceDocumentCapture.supportsNativeScan;

    if (preferNativeBatch) {
      final batch = await _runNativeBatchThenAssign(
        context,
        plan: plan,
      );
      if (batch != null) return batch;
      if (!context.mounted) return null;
      // Fall through to sequential if native cancelled / empty.
    }

    return _runSequential(context, kind: kind, plan: plan);
  }

  static Future<List<WorkspaceScanAssignment>?> _runSingle(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required DocumentCapturePlan plan,
  }) async {
    final step = plan.steps.first;
    final captured = await WorkspaceDocumentScanFlow.captureRawPages(
      context,
      kind: kind,
      pageLimit: 1,
    );
    if (captured == null || captured.isEmpty || !context.mounted) return null;
    final first = captured.first;
    if (!first.isImage) {
      final slot = step.slot ??
          WorkspaceScanTargetSlot(id: step.id, label: step.title);
      return [
        WorkspaceScanAssignment(
          slot: slot,
          bytes: first.bytes,
          fileName: first.fileName,
          contentType: first.contentType,
        ),
      ];
    }
    final refined = await WorkspaceDocumentRefineScreen.open(
      context,
      bytes: first.bytes,
      title: 'Edit ${step.title}',
    );
    if (refined == null || !context.mounted) return null;
    final slot = step.slot ??
        WorkspaceScanTargetSlot(id: step.id, label: step.title);
    return [
      WorkspaceScanAssignment(
        slot: slot,
        bytes: refined,
        fileName: _pngName(first.fileName),
        contentType: 'image/png',
      ),
    ];
  }

  static Future<List<WorkspaceScanAssignment>?> _runNativeBatchThenAssign(
    BuildContext context, {
    required DocumentCapturePlan plan,
  }) async {
    final pages = await WorkspaceDocumentCapture.scanDocumentPages(
      pageLimit: plan.stepCount.clamp(1, 40),
    );
    if (pages.isEmpty || !context.mounted) return null;
    final targets = [
      for (final s in plan.steps)
        s.slot ?? WorkspaceScanTargetSlot(id: s.id, label: s.title),
    ];
    final imageBytes = [for (final p in pages) p.bytes];
    final assigned = await WorkspaceDocumentScanAssignScreen.open(
      context,
      scans: imageBytes,
      targets: targets,
      startTargetIndex: 0,
      title: 'Assign ${plan.documentTitle} pages',
    );
    if (assigned == null) return null;
    return [
      for (final a in assigned)
        WorkspaceScanAssignment(
          slot: a.slot,
          bytes: a.bytes,
          fileName: a.fileName ?? _pngName('scan.png'),
          contentType: a.contentType ?? 'image/png',
        ),
    ];
  }

  static Future<List<WorkspaceScanAssignment>?> _runSequential(
    BuildContext context, {
    required WorkspaceDocCaptureKind kind,
    required DocumentCapturePlan plan,
  }) async {
    final out = <WorkspaceScanAssignment>[];
    for (var i = 0; i < plan.steps.length; i++) {
      if (!context.mounted) return null;
      final step = plan.steps[i];
      final go = await _showStepGuide(
        context,
        plan: plan,
        stepIndex: i,
      );
      if (go != true || !context.mounted) return null;

      final captured = await WorkspaceDocumentScanFlow.captureRawPages(
        context,
        kind: kind,
        pageLimit: 1,
      );
      if (captured == null || captured.isEmpty || !context.mounted) {
        return null;
      }
      final page = captured.first;
      Uint8List bytes = page.bytes;
      var fileName = page.fileName;
      var contentType = page.contentType;

      if (page.isImage) {
        final refined = await WorkspaceDocumentRefineScreen.open(
          context,
          bytes: page.bytes,
          title: 'Edit ${step.title} (${i + 1}/${plan.stepCount})',
        );
        if (refined == null || !context.mounted) return null;
        bytes = refined;
        fileName = _pngName(page.fileName);
        contentType = 'image/png';
      }

      final slot = step.slot ??
          WorkspaceScanTargetSlot(
            id: step.id,
            label: step.title,
            pageIndex: i,
          );
      out.add(
        WorkspaceScanAssignment(
          slot: slot,
          bytes: bytes,
          fileName: fileName,
          contentType: contentType,
        ),
      );
    }
    return out;
  }

  static Future<bool?> _showPreBrief(
    BuildContext context, {
    required DocumentCapturePlan plan,
  }) {
    return showWorkspaceTallSheet<bool>(
      context: context,
      builder: (ctx) => _CaptureBriefSheet(plan: plan),
    );
  }

  static Future<bool?> _showStepGuide(
    BuildContext context, {
    required DocumentCapturePlan plan,
    required int stepIndex,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: _StepGuideBody(
          plan: plan,
          stepIndex: stepIndex,
        ),
      ),
    );
  }

  static String _pngName(String original) {
    final base = original.contains('.')
        ? original.substring(0, original.lastIndexOf('.'))
        : original;
    final safe = base.trim().isEmpty ? 'document' : base.trim();
    return '${safe}_refined.png';
  }
}

class _CaptureBriefSheet extends StatelessWidget {
  const _CaptureBriefSheet({required this.plan});

  final DocumentCapturePlan plan;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'How we will scan',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                plan.documentTitle,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                documentCapturePlanSummary(plan),
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < plan.steps.length; i++) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    child: Text('${i + 1}'),
                  ),
                  title: Text(plan.steps[i].title),
                  subtitle: Text(plan.steps[i].guide),
                ),
                if (i < plan.steps.length - 1)
                  const Padding(
                    padding: EdgeInsets.only(left: 22),
                    child: Icon(Icons.arrow_downward, size: 16),
                  ),
              ],
              const SizedBox(height: 12),
              Text(
                'Follow the order on screen. You can cancel anytime — '
                'nothing is saved until every required step is done.',
                style: GudGideChromeText.description(context),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const AppIcon(GudgideIcon.camera, size: 18),
              label: Text(
                plan.stepCount == 2
                    ? 'Start with front'
                    : 'Start sequence (${plan.stepCount} pages)',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StepGuideBody extends StatelessWidget {
  const _StepGuideBody({
    required this.plan,
    required this.stepIndex,
  });

  final DocumentCapturePlan plan;
  final int stepIndex;

  @override
  Widget build(BuildContext context) {
    final step = plan.steps[stepIndex];
    final isLast = stepIndex >= plan.steps.length - 1;
    final progress = '${stepIndex + 1} of ${plan.stepCount}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Step $progress',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            step.title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            step.guide,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          if (stepIndex > 0) ...[
            const SizedBox(height: 12),
            Text(
              'Already done: ${plan.steps.take(stepIndex).map((s) => s.title).join(', ')}',
              style: GudGideChromeText.description(context),
            ),
          ],
          if (!isLast) ...[
            const SizedBox(height: 8),
            Text(
              'Up next after this: ${plan.steps[stepIndex + 1].title}',
              style: GudGideChromeText.description(context),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const AppIcon(GudgideIcon.camera, size: 18),
            label: Text(step.actionLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
