import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  test('segments always include All Shared Student Work Travel', () {
    for (final pathway in MigrationPathway.values) {
      final segments = visibleSegmentsForPathway(pathway);
      expect(
        segments,
        [
          WorkspaceDocSection.all,
          WorkspaceDocSection.shared,
          WorkspaceDocSection.student,
          WorkspaceDocSection.work,
          WorkspaceDocSection.travel,
        ],
      );
    }
    expect(defaultSegmentForPathway(MigrationPathway.students),
        WorkspaceDocSection.student);
  });

  test('corridor filters identity docs; Student and Work items stay reachable',
      () {
    final items = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
    );
    expect(items.any((i) => i.id == 'cas'), isTrue);
    expect(items.any((i) => i.id == 'cos'), isTrue);
    expect(items.any((i) => i.id == 'passport'), isTrue);
    expect(defaultSegmentForPathway(MigrationPathway.workers),
        WorkspaceDocSection.work);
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

  test('destination NG hides UKVI vault rows and shows NG settlement docs', () {
    final ngDest = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.workers,
      corridor: Corridor.uk,
      destinationCountry: 'NG',
    );
    final ids = ngDest.map((i) => i.id).toSet();
    expect(ids, isNot(contains('cas')));
    expect(ids, isNot(contains('cos')));
    expect(ids, isNot(contains('atas')));
    expect(ids, isNot(contains('brp_visa')));
    expect(ids, contains('nin_settlement'));
    expect(ids, contains('ng_entry_pack'));
    expect(ids, contains('passport'));
    expect(ids, contains('housing_lease'));

    final gbDest = WorkspaceDocumentCatalog.forMember(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
      destinationCountry: 'GB',
    );
    expect(gbDest.any((i) => i.id == 'cas'), isTrue);
    expect(gbDest.any((i) => i.id == 'nin_settlement'), isFalse);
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

  test('UK driving licence Profile link is Shared-only not Travel', () {
    final ukId = WorkspaceDocumentCatalog.byId('uk_id')!;
    expect(ukId.profileLink, WorkspaceDocProfileLink.ukId);
    expect(ukId.sectionTags, [WorkspaceDocSection.shared]);
    expect(ukId.sectionTags.contains(WorkspaceDocSection.travel), isFalse);
    // Why: Ready KPI must not count Shared Profile ID while Travel list hides it.
    final travelOnly = [ukId]
        .where((i) => i.sectionTags.contains(WorkspaceDocSection.travel))
        .toList();
    expect(travelOnly, isEmpty);
  });
}
