import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';

/// One required face/page in a capture sequence (Front, Back, Bio, …).
///
/// Why: dual-sided cards and passport books need ordered coaching — not a
/// free-form multi-page dump the member has to remember.
class DocumentCaptureStep {
  const DocumentCaptureStep({
    required this.id,
    required this.title,
    required this.guide,
    required this.actionLabel,
    this.slot,
  });

  final String id;
  final String title;

  /// Short coaching line shown before this capture.
  final String guide;

  /// Primary CTA (e.g. "Scan front", "Continue to back").
  final String actionLabel;

  /// When set, guided capture assigns the refined bytes to this slot.
  final WorkspaceScanTargetSlot? slot;
}

/// Ordered capture sequence for a document upload.
class DocumentCapturePlan {
  const DocumentCapturePlan({
    required this.documentTitle,
    required this.steps,
  });

  final String documentTitle;
  final List<DocumentCaptureStep> steps;

  bool get isMultiStep => steps.length > 1;

  int get stepCount => steps.length;

  /// Single face — no between-step coaching.
  factory DocumentCapturePlan.single({
    required String documentTitle,
    String stepTitle = 'Document',
    String? guide,
    WorkspaceScanTargetSlot? slot,
  }) {
    return DocumentCapturePlan(
      documentTitle: documentTitle,
      steps: [
        DocumentCaptureStep(
          id: slot?.id ?? 'page_0',
          title: stepTitle,
          guide: guide ??
              'Get a clear, well-lit shot. Fill the frame with the page — '
                  'no fingers over text.',
          actionLabel: 'Scan $stepTitle',
          slot: slot,
        ),
      ],
    );
  }

  /// Plastic / paper ID: Front then Back with an explicit flip prompt.
  factory DocumentCapturePlan.frontAndBack({
    required String documentTitle,
    WorkspaceScanTargetSlot? frontSlot,
    WorkspaceScanTargetSlot? backSlot,
  }) {
    return DocumentCapturePlan(
      documentTitle: documentTitle,
      steps: [
        DocumentCaptureStep(
          id: frontSlot?.id ?? 'front',
          title: 'Front',
          guide:
              'Lay the card flat, photo side up. Keep all four corners in frame '
              'and avoid glare on holograms.',
          actionLabel: 'Scan front',
          slot: frontSlot ??
              const WorkspaceScanTargetSlot(
                id: 'front',
                label: 'Front',
                pageIndex: 0,
              ),
        ),
        DocumentCaptureStep(
          id: backSlot?.id ?? 'back',
          title: 'Back',
          guide:
              'Flip the card over. Scan the back now — barcodes and machine '
              'readable zones must stay sharp.',
          actionLabel: 'Scan back',
          slot: backSlot ??
              const WorkspaceScanTargetSlot(
                id: 'back',
                label: 'Back',
                pageIndex: 1,
              ),
        ),
      ],
    );
  }

  /// Build from assign targets (passport pages, licence faces, checklist peers).
  ///
  /// When [forceFrontBackCopy] is true and there are exactly two targets,
  /// uses Front/Back coaching copy instead of generic page labels.
  factory DocumentCapturePlan.fromTargets(
    List<WorkspaceScanTargetSlot> targets, {
    required String documentTitle,
    bool forceFrontBackCopy = false,
    int startIndex = 0,
  }) {
    if (targets.isEmpty) {
      return DocumentCapturePlan.single(documentTitle: documentTitle);
    }
    final start = startIndex.clamp(0, targets.length - 1);
    final slice = targets.sublist(start);
    if (forceFrontBackCopy && slice.length == 2) {
      return DocumentCapturePlan.frontAndBack(
        documentTitle: documentTitle,
        frontSlot: slice[0],
        backSlot: slice[1],
      );
    }
    if (slice.length == 2 && _looksLikeFrontBack(slice)) {
      return DocumentCapturePlan.frontAndBack(
        documentTitle: documentTitle,
        frontSlot: slice[0],
        backSlot: slice[1],
      );
    }
    final total = slice.length;
    return DocumentCapturePlan(
      documentTitle: documentTitle,
      steps: [
        for (var i = 0; i < slice.length; i++)
          DocumentCaptureStep(
            id: slice[i].id,
            title: slice[i].label,
            guide: _passportOrPageGuide(
              label: slice[i].label,
              index: i,
              total: total,
            ),
            actionLabel: i == 0
                ? 'Scan ${slice[i].label}'
                : 'Next · ${slice[i].label}',
            slot: slice[i],
          ),
      ],
    );
  }

  /// Catalog checklist items that need both faces when scanned as identity.
  static DocumentCapturePlan? forCatalogItem(WorkspaceDocCatalogItem item) {
    if (catalogItemRequiresFrontAndBack(item.id)) {
      return DocumentCapturePlan.frontAndBack(documentTitle: item.title);
    }
    return null;
  }

  static bool _looksLikeFrontBack(List<WorkspaceScanTargetSlot> targets) {
    if (targets.length != 2) return false;
    final a = targets[0].label.trim().toLowerCase();
    final b = targets[1].label.trim().toLowerCase();
    return a.contains('front') && b.contains('back');
  }

  static String _passportOrPageGuide({
    required String label,
    required int index,
    required int total,
  }) {
    final lower = label.trim().toLowerCase();
    if (lower.contains('cover') && !lower.contains('back')) {
      return 'Start with the front cover closed. Fill the frame with the '
          'cover — Step ${index + 1} of $total.';
    }
    if (lower.contains('bio')) {
      return 'Open to the photo / biodata page. Names and dates must be sharp '
          '— Step ${index + 1} of $total.';
    }
    if (lower.contains('back cover') ||
        (lower.contains('back') && lower.contains('cover'))) {
      return 'Finish with the back cover. Step ${index + 1} of $total.';
    }
    if (lower.contains('visa') || lower.contains('stamp')) {
      return 'Turn to the next visa / stamp page in order. Do not skip ahead '
          '— Step ${index + 1} of $total.';
    }
    return 'Scan “$label” next. Keep pages in booklet order — '
        'Step ${index + 1} of $total.';
  }
}

/// Checklist ids that are dual-sided identity papers (Front then Back).
bool catalogItemRequiresFrontAndBack(String checklistItemId) {
  const dual = {
    'national_id',
    'nin_settlement',
    'uk_id',
    'brp_visa',
  };
  return dual.contains(checklistItemId.trim());
}

/// Human summary of the plan for the pre-brief sheet.
String documentCapturePlanSummary(DocumentCapturePlan plan) {
  if (!plan.isMultiStep) {
    return 'One clear capture of ${plan.documentTitle}.';
  }
  if (plan.stepCount == 2 &&
      plan.steps.first.title.toLowerCase().contains('front') &&
      plan.steps.last.title.toLowerCase().contains('back')) {
    return 'You will scan the Front, then flip and scan the Back — in that order.';
  }
  final labels = plan.steps.map((s) => s.title).join(' → ');
  return 'Scan these pages in order: $labels.';
}
