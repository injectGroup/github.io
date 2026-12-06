import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_capture_plan.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';

void main() {
  group('DocumentCapturePlan.frontAndBack', () {
    test('yields Front then Back with flip coaching', () {
      final plan = DocumentCapturePlan.frontAndBack(
        documentTitle: 'UK driving licence',
      );
      expect(plan.stepCount, 2);
      expect(plan.isMultiStep, isTrue);
      expect(plan.steps[0].title, 'Front');
      expect(plan.steps[1].title, 'Back');
      expect(plan.steps[1].guide.toLowerCase(), contains('flip'));
      expect(plan.steps[0].actionLabel.toLowerCase(), contains('front'));
      expect(plan.steps[1].actionLabel.toLowerCase(), contains('back'));
    });
  });

  group('DocumentCapturePlan.fromTargets', () {
    test('preserves passport page order and titles', () {
      final targets = [
        const WorkspaceScanTargetSlot(
          id: 'p0',
          label: 'Front cover',
          pageIndex: 0,
        ),
        const WorkspaceScanTargetSlot(
          id: 'p1',
          label: 'Bio data',
          pageIndex: 1,
        ),
        const WorkspaceScanTargetSlot(
          id: 'p2',
          label: 'Visa page',
          pageIndex: 2,
        ),
        const WorkspaceScanTargetSlot(
          id: 'p3',
          label: 'Back cover',
          pageIndex: 3,
        ),
      ];
      final plan = DocumentCapturePlan.fromTargets(
        targets,
        documentTitle: 'Nigeria passport',
      );
      expect(plan.stepCount, 4);
      expect(plan.steps.map((s) => s.title).toList(), [
        'Front cover',
        'Bio data',
        'Visa page',
        'Back cover',
      ]);
      expect(plan.steps[1].guide.toLowerCase(), contains('biodata'));
      expect(plan.steps[2].guide.toLowerCase(), contains('order'));
    });

    test('startIndex slices remaining pages', () {
      final targets = [
        for (var i = 0; i < 4; i++)
          WorkspaceScanTargetSlot(
            id: 'p$i',
            label: 'Page $i',
            pageIndex: i,
          ),
      ];
      final plan = DocumentCapturePlan.fromTargets(
        targets,
        documentTitle: 'Book',
        startIndex: 2,
      );
      expect(plan.stepCount, 2);
      expect(plan.steps.first.title, 'Page 2');
    });

    test('two Front/Back labels use dual-side copy', () {
      final plan = DocumentCapturePlan.fromTargets(
        const [
          WorkspaceScanTargetSlot(id: 'f', label: 'Front', pageIndex: 0),
          WorkspaceScanTargetSlot(id: 'b', label: 'Back', pageIndex: 1),
        ],
        documentTitle: 'Licence',
      );
      expect(plan.steps[0].title, 'Front');
      expect(plan.steps[1].guide.toLowerCase(), contains('flip'));
    });
  });

  group('catalog dual-side', () {
    test('national_id, uk_id, brp_visa, nin_settlement require front and back', () {
      expect(catalogItemRequiresFrontAndBack('national_id'), isTrue);
      expect(catalogItemRequiresFrontAndBack('uk_id'), isTrue);
      expect(catalogItemRequiresFrontAndBack('brp_visa'), isTrue);
      expect(catalogItemRequiresFrontAndBack('nin_settlement'), isTrue);
      expect(catalogItemRequiresFrontAndBack('passport'), isFalse);
      expect(catalogItemRequiresFrontAndBack('housing_lease'), isFalse);
    });

    test('forCatalogItem returns frontAndBack plan for dual-side ids', () {
      final item = WorkspaceDocumentCatalog.byId('uk_id');
      expect(item, isNotNull);
      final plan = DocumentCapturePlan.forCatalogItem(item!);
      expect(plan, isNotNull);
      expect(plan!.stepCount, 2);
      expect(plan.documentTitle, item.title);
    });

    test('forCatalogItem is null for single-page checklist rows', () {
      final item = WorkspaceDocumentCatalog.byId('cas');
      expect(item, isNotNull);
      expect(DocumentCapturePlan.forCatalogItem(item!), isNull);
    });
  });

  test('documentCapturePlanSummary describes front/back and sequences', () {
    final dual = DocumentCapturePlan.frontAndBack(documentTitle: 'ID');
    expect(
      documentCapturePlanSummary(dual).toLowerCase(),
      contains('front'),
    );
    expect(
      documentCapturePlanSummary(dual).toLowerCase(),
      contains('back'),
    );

    final book = DocumentCapturePlan.fromTargets(
      const [
        WorkspaceScanTargetSlot(id: 'a', label: 'Cover', pageIndex: 0),
        WorkspaceScanTargetSlot(id: 'b', label: 'Bio', pageIndex: 1),
      ],
      documentTitle: 'Passport',
    );
    expect(documentCapturePlanSummary(book), contains('→'));
  });
}
