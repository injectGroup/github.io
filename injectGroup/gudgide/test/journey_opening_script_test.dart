import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';

void main() {
  test('first Journey open may welcome once without dumping scope', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
      isFirstJourneyCompanion: true,
    );
    expect(beats, hasLength(1));
    expect(beats[0], startsWith('Welcome to gudgide.'));
    expect(beats, isNot(contains(def.openingAsk)));
    expect(beats[0].toLowerCase(), isNot(contains('mark as read')));
  });

  test('later Journey steps have no local welcome beats', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
      isFirstJourneyCompanion: false,
    );
    expect(beats, isEmpty);
  });

  test('non-overview first open uses short Journey greeting, not Welcome to title', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: false,
      isFirstJourneyCompanion: true,
    );
    expect(beats, hasLength(1));
    expect(beats[0].toLowerCase(), startsWith('good to have you here'));
    expect(beats[0].toLowerCase(), isNot(contains('welcome to')));
  });

  test('journeyHasPriorCompanionChat detects sibling history', () {
    final overview = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-learn-overview',
    );
    final shortlist = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final journey = JourneyProgress(
      tasks: [
        JourneyTaskState(
          id: overview.id,
          def: overview,
          companionHistory: [
            const JourneyCompanionTurn(role: 'user', text: 'Hello'),
          ],
        ),
        JourneyTaskState(id: shortlist.id, def: shortlist),
      ],
    );
    expect(
      journeyHasPriorCompanionChat(journey, excludeTaskId: shortlist.id),
      isTrue,
    );
    expect(
      journeyHasPriorCompanionChat(journey, excludeTaskId: overview.id),
      isFalse,
    );
  });

  test('host bootstrap uses companionHostStarted flag', () {
    expect(
      journeyNeedsHostBootstrap(history: const [], companionHostStarted: true),
      isFalse,
    );
    expect(
      journeyNeedsHostBootstrap(history: const [], companionHostStarted: false),
      isTrue,
    );
    expect(
      journeyNeedsHostBootstrap(
        history: [
          {'role': 'model', 'text': 'Good to have you here. I will walk this Journey with you.'},
        ],
        companionHostStarted: false,
      ),
      isTrue,
    );
    expect(
      journeyNeedsHostBootstrap(
        history: [
          {'role': 'model', 'text': 'Middlesex — have you applied yet?'},
        ],
        companionHostStarted: false,
      ),
      isFalse,
    );
  });

  test('heal strips Welcome on later steps before user replies', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final history = [
      {'role': 'model', 'text': 'Welcome to ${def.title}.'},
      {
        'role': 'model',
        'text':
            'Course choice, funding, and career aim decide whether study is '
            'worth the cost and which visas follow.',
      },
      {'role': 'model', 'text': def.openingAsk!},
    ];
    final healed = healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: false,
      isFirstJourneyCompanion: false,
    );
    expect(healed, isEmpty);
    expect(
      journeyNeedsHostBootstrap(history: healed, companionHostStarted: false),
      isTrue,
    );
  });

  test('personaliseJourneyOpeningAsk still fuels shortlist gap hints', () {
    final def = JourneyCatalog.allTasks.firstWhere(
      (t) => t.id == 's1-students-school-apply',
    );
    final hint = personaliseJourneyOpeningAsk(
      def: def,
      knownProfile: const {'institution': 'Middlesex University'},
    );
    expect(hint!.toLowerCase(), contains('middlesex'));
    expect(hint.toLowerCase(), isNot(contains('which universities')));
  });

  test('process map lists every stage and the overview step', () {
    final map = JourneyCatalog.processMapForCompanion(
      pathway: MigrationPathway.workers,
    );
    expect(map, contains('Stage 1 · First steps to travelling and living abroad'));
    expect(map, contains('How this journey works'));
    expect(map, contains('Stage 2 ·'));
  });

  test('stage 1 and 2 tasks still set openingAsk as LLM fuel', () {
    for (final t in JourneyCatalog.allTasks) {
      if (t.stageId != 'stage-1' && t.stageId != 'stage-2') continue;
      expect(
        t.openingAsk?.trim().isNotEmpty,
        isTrue,
        reason: t.id,
      );
    }
  });

  test('host start message forbids Welcome to', () {
    expect(kJourneyHostStartMessage, contains('[JOURNEY_HOST_START]'));
    expect(kJourneyHostStartMessage.toLowerCase(), contains('never "welcome'));
    expect(kJourneyFormUpdateMessage, contains('[JOURNEY_FORM_UPDATE]'));
  });

  test('isLegacyForcedStemScopeBeat detects old forced-stem chrome', () {
    expect(
      isLegacyForcedStemScopeBeat(
        'In this step we will your savings timeline shows whether you can.',
      ),
      isTrue,
    );
    expect(
      isLegacyForcedStemScopeBeat('Shall we dig into this step?'),
      isFalse,
    );
  });

  test('isHollowCompanionReply detects empty and server stub', () {
    expect(isHollowCompanionReply(null), isTrue);
    expect(isHollowCompanionReply(''), isTrue);
    expect(isHollowCompanionReply(kHollowGroundedFallback), isTrue);
    expect(isHollowCompanionReply('Shall we dig into this step?'), isFalse);
  });

  test('Documents vault heal rewrites Aptech to credentials', () {
    final healed = healDocumentsVaultBrandNames(
      history: [
        {
          'role': 'model',
          'text':
              'With your Aptech diploma and WAEC slip safely assembled, shall we '
              'open Documents?',
        },
        {'role': 'user', 'text': 'Yes'},
      ],
      taskId: kDocumentsVaultTaskId,
      institution: 'Aptech',
    );
    expect(healed.first['text']!.toLowerCase(), contains('credentials'));
    expect(healed.first['text']!.toLowerCase(), isNot(contains('aptech')));
    expect(healed[1]['text'], 'Yes');
  });

  test('Documents vault scrub leaves other tasks alone', () {
    final history = [
      {'role': 'model', 'text': 'Your Aptech diploma is noted for CAS.'},
    ];
    final healed = healDocumentsVaultBrandNames(
      history: history,
      taskId: 's3-students-cas',
      institution: 'Aptech',
    );
    expect(identical(healed, history), isTrue);
  });

  test('heals IOM TB booking nags on FX after TB step verified', () {
    final healed = healClosedLogisticsReminders(
      history: [
        {
          'role': 'model',
          'text':
              'With your flight locked in, do keep a watchful eye on booking '
              'your IOM TB test and visa appointment slots in Lagos.\n\n'
              'Now, currency fluctuations can quietly eat into your landing runway.',
        },
      ],
      taskId: 's3-fx-transfer',
      tbStepVerified: true,
      vacStepVerified: true,
    );
    expect(healed.single['text']!.toLowerCase(), contains('currency'));
    expect(healed.single['text']!.toLowerCase(), isNot(contains('iom')));
    expect(healed.single['text']!.toLowerCase(), isNot(contains('tb test')));
  });

  test('heals provisional visa interview nags after visa decision verified', () {
    final healed = healClosedLogisticsReminders(
      history: [
        {
          'role': 'model',
          'text':
              'While keeping an eye on your provisional 30 December visa '
              'interview window, we need to make sure your accommodation plans '
              'stay completely protected from overseas rental fraud.\n\n'
              'Even though you have lined up a private room for Middlesex, keep '
              'these essential watch-fors front and centre:',
        },
      ],
      taskId: 's3-scam-housing',
      tbStepVerified: true,
      vacStepVerified: true,
      visaDecisionVerified: true,
    );
    final text = healed.single['text']!.toLowerCase();
    expect(text, contains('middlesex'));
    expect(text, contains('watch-fors'));
    expect(text, isNot(contains('visa interview')));
    expect(text, isNot(contains('30 december')));
    expect(text, isNot(contains('provisional')));
  });
}
