import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('advisor checkpoints are hidden while advisors are off (Apple v1)', () {
    expect(FeatureFlags.advisors, isFalse);
    final seeded = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers);
    expect(
      seeded.where((t) => t.kind == JourneyTaskKind.advisorCheckpoint),
      isEmpty,
    );

    // Why: a task persisted before the flag existed must not block its stage.
    final advisorDef = JourneyCatalog.allTasks
        .firstWhere((t) => t.kind == JourneyTaskKind.advisorCheckpoint);
    final progress = JourneyProgress(
      tasks: [
        JourneyTaskState(id: advisorDef.id, def: advisorDef),
      ],
    );
    expect(progress.tasksForStage(advisorDef.stageId), isEmpty);
  });

  test('britishCitizen pack spans stages 1–7 and hides visa dossiers', () {
    final tasks = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.britishCitizen,
    );
    final ids = tasks.map((t) => t.id).toSet();
    final stages = tasks.map((t) => t.stageId).toSet();

    expect(stages, containsAll([
      'stage-1',
      'stage-2',
      'stage-3',
      'stage-4',
      'stage-5',
      'stage-6',
      'stage-7',
    ]));
    expect(ids, contains('s1-citizen-british-passport'));
    expect(ids, contains('s2-citizen-shipping'));
    expect(ids, contains('s3-citizen-learn-repatriation'));
    expect(ids, contains('s4-citizen-ni-id'));
    expect(ids, contains('s5-citizen-dual-tax'));
    expect(ids, contains('s6-citizen-sponsor-family'));
    expect(ids, contains('s7-citizen-wealth-plan'));

    expect(ids, isNot(contains('s3-learn-visa')));
    expect(ids, isNot(contains('s3-advisor-previsa')));
    expect(ids, isNot(contains('s3-workers-cos')));
    expect(ids, isNot(contains('s4-digital-status')));
  });

  test('workers still see visa briefing tasks', () {
    final ids = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(ids, contains('s3-learn-visa'));
    expect(ids, contains('s3-workers-cos'));
    expect(ids, isNot(contains('s1-citizen-british-passport')));
    // Why: single-chip exam-first picker was not a real choice; guide covers route.
    expect(ids, isNot(contains('s1-workers-track-choice')));
  });

  test('students get Stage 4–5 retention ACT pack (Apple-safe)', () {
    final ids = JourneyCatalog.tasksFor(pathway: MigrationPathway.students)
        .map((t) => t.id)
        .toSet();
    expect(ids, contains('s4-students-campus-first'));
    expect(ids, contains('s5-students-work-rules'));
    expect(ids, contains('s5-students-land-job-search'));
    expect(ids, contains('s5-students-network-compete'));
    expect(ids, contains('s5-students-sponsor-ready'));
    final workers = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(workers, isNot(contains('s5-students-work-rules')));
  });

  test('Journey catalog and models have no whyItMatters field', () {
    // Why: purpose copy lives in companion chat — do not resurrect the field.
    final models = File('lib/features/journey/journey_models.dart').readAsStringSync();
    final catalog =
        File('lib/features/journey/journey_catalog.dart').readAsStringSync();
    expect(models.contains('whyItMatters'), isFalse);
    expect(RegExp(r'\bwhyItMatters\s*:').hasMatch(catalog), isFalse);
  });

  test('stage 1 overview has no stacked chat or profile CTA', () {
    final overview = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-learn-overview');
    final body = overview.learnBody?.toLowerCase() ?? '';
    expect(body, contains('timeline'));
    expect(body, contains('stage'));
    expect(body, isNot(contains('speak to your guide')));
    expect(body, isNot(contains('already knows')));
    final workersAudit = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-workers-credential-audit');
    final workersBody = workersAudit.learnBody?.toLowerCase() ?? '';
    expect(workersBody, contains('qualification'));
    expect(workersBody, isNot(contains('speak to your guide')));
  });

  test('stage 1 overview and credential audit collectFields do not overlap', () {
    final overview = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-learn-overview');
    final workersAudit = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's1-workers-credential-audit');
    final overviewFields = resolveJourneyCollectFields(overview);
    final auditFields = resolveJourneyCollectFields(workersAudit);
    expect(overviewFields, containsAll(['timelineNote', 'openToOtherDestinations']));
    expect(overviewFields, isNot(contains('salaryAmount')));
    expect(overviewFields, isNot(contains('highestQualification')));
    expect(auditFields, contains('highestQualification'));
    expect(auditFields, contains('salaryAmount'));
    expect(overviewFields.toSet().intersection(auditFields.toSet()), isEmpty);
    for (final key in [...overviewFields, ...auditFields]) {
      expect(kRelocationProfileKeys.contains(key), isTrue, reason: key);
    }
  });

  test('catalogue ids are unique and stage 1 ids keep the free-tier prefix', () {
    final ids = JourneyCatalog.allTasks.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length);
    // Why: firestore.rules and functions/lib/aiQuota.js only let Free members
    // write tasks whose id matches `s1-…`.
    for (final task in JourneyCatalog.allTasks) {
      final stageNumber = task.stageId.replaceFirst('stage-', '');
      expect(task.id, startsWith('s$stageNumber-'), reason: task.id);
    }
  });

  test('corridor-only tasks reach the matching corridor only', () {
    final nigeria = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      corridor: Corridor.nigeria,
    ).map((t) => t.id).toSet();
    final uk = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      corridor: Corridor.uk,
    ).map((t) => t.id).toSet();

    expect(nigeria, contains('s1-ng-nin-passport-link'));
    expect(nigeria, contains('s3-ng-visa-appointment'));
    expect(uk, isNot(contains('s1-ng-nin-passport-link')));
    expect(uk, isNot(contains('s3-ng-visa-appointment')));
    // Shared steps stay on both corridors.
    expect(uk, contains('s1-scam-visa-fraud'));
    expect(nigeria, contains('s1-scam-visa-fraud'));
  });

  test('VAC biometrics learnBody requires pack, TB when needed, and calendar', () {
    final vac = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-ng-visa-appointment',
    );
    expect(vac.learnBody, contains('TB certificate'));
    expect(vac.learnBody, contains('confirm each item is ready'));
    expect(vac.learnBody, contains('~2-day'));
    expect(vac.learnBody, contains('prefer'));
    expect(vac.learnBody, contains('stuck-help'));
    expect(vac.learnBody, contains('already booked/done'));
    expect(vac.learnBody, contains('Never close on the date alone'));
    expect(vac.openingAsk, contains('TB'));
    expect(vac.openingAsk, contains('stuck'));
  });

  test('pathway-specific gap tasks reach their pathway only', () {
    final students = JourneyCatalog.tasksFor(pathway: MigrationPathway.students)
        .map((t) => t.id)
        .toSet();
    final workers = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(students, contains('s1-students-atas'));
    expect(workers, isNot(contains('s1-students-atas')));
    expect(workers, contains('s1-workers-dbs'));
    expect(students, isNot(contains('s1-workers-dbs')));
  });

  test('destination NG gets end-to-end pack and hides UKVI tasks', () {
    final ngWorkers = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      destinationCountry: 'NG',
    ).map((t) => t.id).toSet();
    expect(ngWorkers, contains('s1-ng-dest-overview'));
    expect(ngWorkers, contains('s1-ng-dest-workers-offer'));
    expect(ngWorkers, contains('s2-ng-dest-fx-runway'));
    expect(ngWorkers, contains('s3-ng-dest-flights-book'));
    expect(ngWorkers, contains('s3-ng-dest-confirm-arrived'));
    expect(ngWorkers, contains('s4-ng-dest-first-90'));
    expect(ngWorkers, contains('s4-ng-dest-nin-identity'));
    expect(ngWorkers, contains('s5-ng-dest-career-edu'));
    expect(ngWorkers, contains('s5-ng-dest-cv-localise'));
    expect(ngWorkers, contains('s6-ng-dest-family-edu'));
    expect(ngWorkers, contains('s6-ng-dest-school-transition'));
    expect(ngWorkers, contains('s7-ng-dest-wealth-edu'));
    expect(ngWorkers, contains('s7-ng-dest-emergency-buffer'));
    expect(ngWorkers, isNot(contains('s3-workers-cos')));
    expect(ngWorkers, isNot(contains('s1-learn-overview')));

    final stages = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      destinationCountry: 'NG',
    ).map((t) => t.stageId).toSet();
    expect(stages, containsAll([
      'stage-1',
      'stage-2',
      'stage-3',
      'stage-4',
      'stage-5',
      'stage-6',
      'stage-7',
    ]));

    final ukCorridorNg = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      corridor: Corridor.uk,
      destinationCountry: 'NG',
    ).map((t) => t.id).toSet();
    expect(ukCorridorNg, contains('s1-uk-exit-awareness'));
    expect(ukCorridorNg, contains('s2-uk-shipping-exit'));

    final gbWorkers = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.workers,
      destinationCountry: 'GB',
    ).map((t) => t.id).toSet();
    expect(gbWorkers, contains('s1-learn-overview'));
    expect(gbWorkers, contains('s3-workers-cos'));
    expect(gbWorkers, isNot(contains('s1-ng-dest-overview')));

    final ngCitizen = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.nigerianCitizen,
      destinationCountry: 'NG',
    ).map((t) => t.id).toSet();
    expect(ngCitizen, contains('s1-ng-citizen-return'));
    expect(ngCitizen, contains('s4-ng-citizen-admin'));
    expect(ngCitizen, contains('s5-ng-citizen-dual-tax'));
    expect(ngCitizen, isNot(contains('s3-ng-dest-entry-prep')));
  });

  test('null destinationCountry keeps GB catalogue behaviour', () {
    final legacy = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(legacy, contains('s1-learn-overview'));
    expect(legacy, contains('s3-workers-cos'));
    expect(legacy, isNot(contains('s1-ng-dest-overview')));
  });

  test('every submit_text and submit_file task has a collectFields contract', () {
    for (final task in JourneyCatalog.allTasks) {
      final fields = resolveJourneyCollectFields(task);
      for (final key in fields) {
        expect(kRelocationProfileKeys.contains(key), isTrue, reason: '${task.id}:$key');
      }
      switch (task.kind) {
        case JourneyTaskKind.submitText:
        case JourneyTaskKind.submitFile:
          expect(
            fields,
            isNotEmpty,
            reason: '${task.id} (${task.kind.name}) needs collectFields',
          );
        case JourneyTaskKind.calculator:
        case JourneyTaskKind.advisorCheckpoint:
          expect(
            fields,
            isEmpty,
            reason: '${task.id} (${task.kind.name}) must not interview',
          );
        case JourneyTaskKind.learn:
          break;
      }
    }
  });

  test('landing cash learnBody includes FX contingency and defers transit', () {
    final cash = JourneyCatalog.allTasks
        .firstWhere((t) => t.id == 's3-landing-cash');
    final body = cash.learnBody?.toLowerCase() ?? '';
    expect(body, contains('cash'));
    expect(body, contains('fx'));
    expect(body, contains('citymapper'));
    expect(body, contains('booked or done'));
  });

  test('Student path stays study-framed in Stages 1–4 purpose/housing', () {
    final studentTasks = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.students,
    );
    final ids = studentTasks.map((t) => t.id).toSet();
    final titles = {
      for (final t in studentTasks) t.id: t.title.toLowerCase(),
    };

    expect(ids, contains('s3-students-purpose-prep'));
    expect(ids, contains('s3-students-housing-search'));
    expect(ids, isNot(contains('s3-purpose-prep')));
    expect(ids, isNot(contains('s3-workers-purpose-prep')));
    expect(ids, isNot(contains('s3-housing-search')));
    expect(ids, isNot(contains('s3-workers-housing-search')));
    expect(ids, isNot(contains('s1-sponsorship-edge-profile')));

    expect(titles['s3-students-purpose-prep'], contains('pre-travel'));
    expect(titles['s3-students-purpose-prep'], contains('school'));
    expect(titles['s3-students-purpose-prep'], isNot(contains('job')));
    expect(titles['s3-students-housing-search'], contains('halls'));
    expect(titles['s3-students-housing-search'], isNot(contains('near work')));

    // Why: Stage 5 Student career steps are intentional — not Stage 3 bleed.
    expect(ids, contains('s5-students-work-rules'));
    expect(ids, contains('s5-students-land-job-search'));

    final workerIds = JourneyCatalog.tasksFor(pathway: MigrationPathway.workers)
        .map((t) => t.id)
        .toSet();
    expect(workerIds, contains('s3-workers-purpose-prep'));
    expect(workerIds, contains('s3-workers-housing-search'));
    expect(workerIds, contains('s1-sponsorship-edge-profile'));
    expect(workerIds, isNot(contains('s3-students-purpose-prep')));
    expect(workerIds, isNot(contains('s3-purpose-prep')));
  });

  test('Stage 3 end-to-end arrival order and coverage', () {
    final stage3 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-3')
        .map((t) => t.id)
        .toList();
    final ids = stage3.toSet();
    expect(
      ids,
      containsAll([
        's3-visa-decision',
        's3-students-purpose-prep',
        's3-workers-purpose-prep',
        's3-family-purpose-prep',
        's3-purpose-prep',
        's3-students-housing-search',
        's3-workers-housing-search',
        's3-housing-search',
        's3-scam-housing',
        's3-housing-lease',
        's3-fx-transfer',
        's3-landing-cash',
        's3-housing-move-in',
        's3-flights-book',
        's3-travel-day',
        's3-airport-transit',
        's3-confirm-arrived',
        's3-tb-test',
        's3-documents-vault',
      ]),
    );

    // Why: TB/vault → visa decision → pre-travel → housing; scam + lease before FX.
    expect(
      stage3.indexOf('s3-tb-test'),
      lessThan(stage3.indexOf('s3-visa-decision')),
    );
    expect(
      stage3.indexOf('s3-documents-vault'),
      lessThan(stage3.indexOf('s3-visa-decision')),
    );
    expect(
      stage3.indexOf('s3-visa-decision'),
      lessThan(stage3.indexOf('s3-students-purpose-prep')),
    );
    expect(
      stage3.indexOf('s3-visa-decision'),
      lessThan(stage3.indexOf('s3-students-housing-search')),
    );
    expect(
      stage3.indexOf('s3-tb-test'),
      lessThan(stage3.indexOf('s3-students-purpose-prep')),
    );
    expect(
      stage3.indexOf('s3-documents-vault'),
      lessThan(stage3.indexOf('s3-students-purpose-prep')),
    );
    expect(
      stage3.indexOf('s3-purpose-prep'),
      lessThan(stage3.indexOf('s3-housing-search')),
    );
    expect(
      stage3.indexOf('s3-students-purpose-prep'),
      lessThan(stage3.indexOf('s3-students-housing-search')),
    );
    expect(
      stage3.indexOf('s3-workers-purpose-prep'),
      lessThan(stage3.indexOf('s3-workers-housing-search')),
    );
    expect(
      stage3.indexOf('s3-scam-housing'),
      lessThan(stage3.indexOf('s3-housing-search')),
    );
    expect(
      stage3.indexOf('s3-scam-housing'),
      lessThan(stage3.indexOf('s3-students-housing-search')),
    );
    expect(
      stage3.indexOf('s3-scam-housing'),
      lessThan(stage3.indexOf('s3-housing-lease')),
    );
    expect(
      stage3.indexOf('s3-housing-lease'),
      lessThan(stage3.indexOf('s3-fx-transfer')),
    );
    expect(
      stage3.indexOf('s3-fx-transfer'),
      lessThan(stage3.indexOf('s3-deposit-protection')),
    );
    expect(
      stage3.indexOf('s3-deposit-protection'),
      lessThan(stage3.indexOf('s3-landing-cash')),
    );
    expect(
      stage3.indexOf('s3-landing-cash'),
      lessThan(stage3.indexOf('s3-housing-move-in')),
    );
    expect(
      stage3.indexOf('s3-housing-move-in'),
      lessThan(stage3.indexOf('s3-flights-book')),
    );
    expect(
      stage3.indexOf('s3-flights-book'),
      lessThan(stage3.indexOf('s3-travel-day')),
    );
    expect(
      stage3.indexOf('s3-travel-day'),
      lessThan(stage3.indexOf('s3-airport-transit')),
    );
    expect(
      stage3.indexOf('s3-airport-transit'),
      lessThan(stage3.indexOf('s3-confirm-arrived')),
    );

    final fx = JourneyCatalog.allTasks.firstWhere((t) => t.id == 's3-fx-transfer');
    final fxBody = fx.learnBody!.toLowerCase();
    expect(fxBody, contains('fx'));
    expect(fxBody, contains('rate'));
    expect(fxBody, contains('buffer'));
    expect(fxBody, contains('transfer'));
    expect(fxBody, contains('months'));
    expect(fx.title.toLowerCase(), contains('exchange'));

    final search = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-students-housing-search',
    );
    expect(search.learnBody!.toLowerCase(), contains('deposit'));
    expect(search.learnBody!.toLowerCase(), contains('viewing'));
    expect(
      JourneyCatalog.allTasks
          .firstWhere((t) => t.id == 's3-purpose-prep')
          .title
          .toLowerCase(),
      isNot(contains('job')),
    );

    final scamHousing = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-scam-housing',
    );
    expect(scamHousing.title.toLowerCase(), contains('safe housing search'));
    expect(scamHousing.learnBody!.toLowerCase(), contains('western union'));
    expect(scamHousing.learnBody!.toLowerCase(), contains('deposit'));

    final writtenTerms = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-housing-lease',
    );
    expect(writtenTerms.stageId, 'stage-3');
    expect(writtenTerms.title.toLowerCase(), contains('written terms'));
    expect(writtenTerms.learnBody!.toLowerCase(), contains('sample'));
    expect(writtenTerms.learnBody!.toLowerCase(), contains('private ai'));
    expect(writtenTerms.learnBody!.toLowerCase(), contains('right-to-rent'));
    expect(writtenTerms.learnBody!.toLowerCase(), contains('share code'));

    final depositProtection = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-deposit-protection',
    );
    expect(depositProtection.stageId, 'stage-3');
    expect(depositProtection.title.toLowerCase(), contains('before you pay'));
    expect(depositProtection.learnBody!.toLowerCase(), contains('protection'));
    expect(depositProtection.learnBody!.toLowerCase(), contains('before'));
    expect(
      depositProtection.openingAsk!.toLowerCase(),
      anyOf(contains('halls'), contains('no private deposit')),
    );

    final tenancyRights = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's4-tenancy-rights',
    );
    expect(tenancyRights.title.toLowerCase(), contains('confirm'));
    expect(tenancyRights.learnBody!.toLowerCase(), contains('stage 3'));
    expect(
      tenancyRights.learnBody!.toLowerCase(),
      contains('not the first time'),
    );

    final moveInPack = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's4-housing',
    );
    expect(moveInPack.title.toLowerCase(), contains('move-in'));
    expect(moveInPack.title.toLowerCase(), isNot(contains('tenancy agreement')));
    expect(moveInPack.kind, JourneyTaskKind.submitText);

    // Stage 4 day-one cluster before GP/bank and optional settle.
    final stage4 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-4')
        .map((t) => t.id)
        .toList();
    expect(
      stage4.indexOf('s4-mobile-phone'),
      lessThan(stage4.indexOf('s4-housing')),
    );
    expect(
      stage4.indexOf('s4-housing'),
      lessThan(stage4.indexOf('s4-utilities')),
    );
    expect(
      stage4.indexOf('s4-utilities'),
      lessThan(stage4.indexOf('s4-tenancy-rights')),
    );
    expect(
      stage4.indexOf('s4-tenancy-rights'),
      lessThan(stage4.indexOf('s4-healthcare')),
    );
    expect(
      stage4.indexOf('s4-scam-housing-job'),
      lessThan(stage4.indexOf('s4-healthcare')),
    );
    expect(
      stage4.indexOf('s4-students-campus-first'),
      lessThan(stage4.indexOf('s4-mobile-phone')),
    );
    expect(
      stage4.indexOf('s4-tenancy-rights'),
      lessThan(stage4.indexOf('s4-tv-licence')),
    );
    expect(
      stage4.indexOf('s4-dentist'),
      lessThan(stage4.indexOf('s4-scam-remittance')),
    );

    final moveIn = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-housing-move-in',
    );
    expect(moveIn.learnBody!.toLowerCase(), contains('housing search'));
    expect(moveIn.learnBody!.toLowerCase(), contains('one or two days'));
    expect(moveIn.learnBody!.toLowerCase(), contains('written-terms'));

    final transit = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-airport-transit',
    );
    expect(transit.learnBody!.toLowerCase(), contains('citymapper'));
    expect(transit.learnBody!.toLowerCase(), contains('black cab'));
  });

  test('Stage 3 documents vault steers to Documents and confirms digital save', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-documents-vault',
    );
    expect(def.stageId, 'stage-3');
    expect(def.kind, JourneyTaskKind.submitText);
    expect(resolveJourneyCollectFields(def), ['otherNote']);
    expect(def.learnBody, contains('workspace.documents'));
    expect(def.learnBody!.toLowerCase(), contains('confirm'));
    expect(def.learnBody!.toLowerCase(), contains('credentials'));
    expect(def.learnBody!.toLowerCase(), contains('never'));
    expect(def.learnBody!.toLowerCase(), contains('do not say aptech'));
    expect(def.openingAsk!.toLowerCase(), contains('documents'));

    for (final pathway in MigrationPathway.values) {
      final ids = JourneyCatalog.tasksFor(pathway: pathway).map((t) => t.id);
      expect(
        ids,
        contains('s3-documents-vault'),
        reason: '${pathway.name} should see the Documents vault check',
      );
    }
  });

  test('Stage 3 act-loop split: flights, cash, TB', () {
    final ids = JourneyCatalog.allTasks.map((t) => t.id).toSet();
    expect(ids, containsAll(['s3-flights-book', 's3-landing-cash', 's3-tb-test']));
    expect(ids, isNot(contains('s3-landing-plan')));
    expect(ids, isNot(contains('s3-citizen-landing-plan')));

    final flights = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-flights-book',
    );
    expect(resolveJourneyCollectFields(flights), containsAll([
      'timelineNote',
      'otherNote',
    ]));
    expect(flights.learnBody, contains('book'));
    expect(flights.learnBody, contains('stuck-help'));
    expect(flights.learnBody, contains('preferred remind'));
    expect(flights.learnBody, contains('already booked/done'));

    final cash = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's3-landing-cash',
    );
    expect(cash.learnBody, contains('cash'));

    final tb = JourneyCatalog.allTasks.firstWhere((t) => t.id == 's3-tb-test');
    expect(tb.learnBody, contains('appointment date'));
    expect(tb.learnBody, contains('stuck-help'));
    expect(tb.learnBody, contains('already booked/done'));
    expect(tb.openingAsk, contains('TB'));
    expect(tb.openingAsk, contains('stuck'));

    final citizen = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.britishCitizen,
    ).map((t) => t.id).toSet();
    expect(citizen, contains('s3-flights-book'));
    expect(citizen, contains('s3-landing-cash'));
    expect(citizen, isNot(contains('s3-tb-test')));
  });

  test('Conditional settle/career steps use check wording and N/A openingAsks', () {
    JourneyTaskDef byId(String id) =>
        JourneyCatalog.allTasks.firstWhere((t) => t.id == id);

    expect(byId('s4-council-tax').title, contains('Check Council Tax'));
    expect(
      byId('s4-council-tax').openingAsk!.toLowerCase(),
      isNot(contains('have you registered')),
    );
    expect(
      byId('s4-council-tax').openingAsk!.toLowerCase(),
      contains('exemption'),
    );

    expect(byId('s4-utilities').title, contains('Check utilities'));
    expect(byId('s4-dentist').title, contains('Check dentist'));
    expect(byId('s4-driving-licence').title, contains('Check driving'));
    expect(byId('s2-translations').title, contains('Check if you need'));
    expect(
      byId('s2-translations').openingAsk!.toLowerCase(),
      contains('already in english'),
    );
    expect(byId('s5-license').title, contains('Check if you need'));
    expect(byId('s5-self-assessment').title, contains('Check if you need'));
    expect(byId('s5-pension').title.toLowerCase(), contains('when employed'));
    expect(byId('s5-payslip').title.toLowerCase(), contains('when you have'));
    expect(byId('s5-tax-code').title.toLowerCase(), contains('when employed'));
    expect(byId('s6-family-sponsor').title, contains('Check family sponsorship'));
    expect(
      byId('s6-citizen-sponsor-family').title,
      contains('Check sponsoring family'),
    );
    expect(
      byId('s4-tenancy-rights').openingAsk!.toLowerCase(),
      contains('halls'),
    );
  });

  test('Teach-before-commit order across stages', () {
    final stage1 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-1')
        .map((t) => t.id)
        .toList();
    expect(
      stage1.indexOf('s1-scam-visa-fraud'),
      lessThan(stage1.indexOf('s1-students-school-apply')),
    );
    expect(
      stage1.indexOf('s1-data-protection'),
      lessThan(stage1.indexOf('s1-students-school-apply')),
    );

    final stage2 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-2')
        .map((t) => t.id)
        .toList();
    expect(
      stage2.indexOf('s2-translations'),
      lessThan(stage2.indexOf('s2-students-pof')),
    );
    expect(
      stage2.indexOf('s2-translations'),
      lessThan(stage2.indexOf('s2-workers-salary-threshold')),
    );

    final stage5 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-5')
        .map((t) => t.id)
        .toList();
    expect(
      stage5.indexOf('s5-students-work-rules'),
      lessThan(stage5.indexOf('s5-tax-code')),
    );
    expect(
      stage5.indexOf('s5-payslip'),
      lessThan(stage5.indexOf('s5-tax-code')),
    );
    expect(
      stage5.indexOf('s5-payslip'),
      lessThan(stage5.indexOf('s5-pension')),
    );

    final stage6 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-6')
        .map((t) => t.id)
        .toList();
    expect(
      stage6.indexOf('s6-learn-family'),
      lessThan(stage6.indexOf('s6-family-sponsor')),
    );
    expect(
      stage6.indexOf('s6-remittance-edu'),
      lessThan(stage6.indexOf('s6-remittance-comparison')),
    );
    expect(
      stage6.indexOf('s6-remittance-edu'),
      stage6.indexOf('s6-remittance-comparison') - 1,
    );

    final stage7 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-7')
        .map((t) => t.id)
        .toList();
    expect(
      stage7.indexOf('s7-host-wealth'),
      lessThan(stage7.indexOf('s7-wealth-plan')),
    );
    expect(
      stage7.indexOf('s7-wealth-plan'),
      lessThan(stage7.indexOf('s7-home-invest')),
    );

    final ngStage3 = JourneyCatalog.allTasks
        .where((t) => t.stageId == 'stage-3' && t.id.startsWith('s3-ng-dest-'))
        .map((t) => t.id)
        .toList();
    expect(
      ngStage3.indexOf('s3-ng-dest-scam-agents'),
      lessThan(ngStage3.indexOf('s3-ng-dest-temp-housing')),
    );
    expect(
      ngStage3.indexOf('s3-ng-dest-scam-agents'),
      lessThan(ngStage3.indexOf('s3-ng-dest-flights-book')),
    );

    final remittanceAct = journeyActContractFor('s4-scam-remittance');
    expect(remittanceAct, isNotNull);
    expect(remittanceAct!.command.toLowerCase(), contains('do not lock'));
    expect(remittanceAct.command.toLowerCase(), isNot(contains('name the regulated provider')));
    expect(remittanceAct.proofHint.toLowerCase(), contains('no brand pick'));
  });
}
