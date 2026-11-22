import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  test('student pathway shows Student segment and CAS item', () {
    final segments = visibleSegmentsForPathway(MigrationPathway.students);
    expect(segments, contains(WorkspaceDocSection.student));
    expect(segments, isNot(contains(WorkspaceDocSection.work)));
    expect(defaultSegmentForPathway(MigrationPathway.students),
        WorkspaceDocSection.student);

    final items = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
    );
    expect(items.any((i) => i.id == 'cas'), isTrue);
    expect(items.any((i) => i.id == 'cos'), isFalse);
    expect(items.any((i) => i.id == 'passport'), isTrue);
  });

  test('worker pathway shows Work segment and CoS item', () {
    final segments = visibleSegmentsForPathway(MigrationPathway.workers);
    expect(segments, contains(WorkspaceDocSection.work));
    expect(defaultSegmentForPathway(MigrationPathway.workers),
        WorkspaceDocSection.work);

    final items = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.workers,
      corridor: Corridor.nigeria,
    );
    expect(items.any((i) => i.id == 'cos'), isTrue);
    expect(items.any((i) => i.id == 'cas'), isFalse);
  });

  test('UK corridor drops NIN slip; Nigeria drops UK ID', () {
    final uk = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.workers,
      corridor: Corridor.uk,
    );
    expect(uk.any((i) => i.id == 'national_id'), isFalse);
    expect(uk.any((i) => i.id == 'uk_id'), isTrue);

    final ng = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.workers,
      corridor: Corridor.nigeria,
    );
    expect(ng.any((i) => i.id == 'national_id'), isTrue);
    expect(ng.any((i) => i.id == 'uk_id'), isFalse);
  });

  test('journey task maps into checklist ids', () {
    expect(checklistIdForJourneyTask('s3-workers-cos'), 'cos');
    expect(checklistIdForJourneyTask('s3-students-cas'), isNull);
    expect(checklistIdForJourneyTask('unknown'), isNull);
  });

  test('readiness counts missing uploaded and needs_recheck', () {
    final passport = WorkspaceDocumentCatalog.byId('passport')!;
    final rows = [
      WorkspaceChecklistRow(
        item: passport,
        status: WorkspaceChecklistStatus.uploaded,
      ),
      WorkspaceChecklistRow(
        item: WorkspaceDocumentCatalog.byId('tb_cert')!,
        status: WorkspaceChecklistStatus.missing,
      ),
      WorkspaceChecklistRow(
        item: WorkspaceDocumentCatalog.byId('brp_visa')!,
        status: WorkspaceChecklistStatus.needsRecheck,
      ),
    ];
    final r = computeDocReadiness(rows);
    expect(r.total, 3);
    expect(r.ready, 1);
    expect(r.missing, 1);
    expect(r.needsRecheck, 1);
    expect(r.progress, closeTo(1 / 3, 0.001));
  });

  test('passport appears under shared student work and travel tags', () {
    final passport = WorkspaceDocumentCatalog.byId('passport')!;
    expect(
      passport.sectionTags,
      containsAll([
        WorkspaceDocSection.shared,
        WorkspaceDocSection.student,
        WorkspaceDocSection.work,
        WorkspaceDocSection.travel,
      ]),
    );
  });
}
