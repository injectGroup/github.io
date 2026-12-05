import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Static Journey curriculum: all pathways × stages 1–7 (stubs for scaffold).
///
/// Copy contract (one job per surface — say each point once):
/// - [JourneyStageDef.summary]: stage overview on Journey list only
/// - [JourneyTaskDef.learnBody] / [JourneyTaskDef.openingAsk]: companion LLM
///   fuel only — **never** task-sheet page chrome under the nav
/// - No `whyItMatters` field — purpose copy lives in companion chat only
/// - Opening: Journey-level welcome once; later steps cold-open via host LLM;
///   sheet shows Progress above companion only
class JourneyCatalog {
  JourneyCatalog._();

  static const stages = <JourneyStageDef>[
    JourneyStageDef(
      id: 'stage-1',
      number: 1,
      title: 'First steps to travelling and living abroad',
      summary:
          'Confirm your starting point, then deepen the details that decide your route.',
    ),
    JourneyStageDef(
      id: 'stage-2',
      number: 2,
      title: 'Capital, funding and credentialing',
      summary: 'Plan money and proofs, then gather credentials and English evidence.',
    ),
    JourneyStageDef(
      id: 'stage-3',
      number: 3,
      title: 'Application, visa and arrival',
      summary:
          'File the visa, confirm the decision, meet pre-travel requirements, '
          'then find housing scam-safe, check written terms, protect money from '
          'FX swings, book travel, and reach your place.',
    ),
    JourneyStageDef(
      id: 'stage-4',
      number: 4,
      title: 'First 90 days',
      summary:
          'Legal setup, healthcare, banking, and move-in settlement after '
          'arrival.',
    ),
    JourneyStageDef(
      id: 'stage-5',
      number: 5,
      title: 'Career acceleration and income growth',
      summary: 'Localise your CV, fix tax codes, and grow income legally.',
    ),
    JourneyStageDef(
      id: 'stage-6',
      number: 6,
      title: 'Cross-border life and family',
      summary:
          'Education on family support, sponsorship thresholds, and settlement tracking.',
      educationOnly: true,
    ),
    JourneyStageDef(
      id: 'stage-7',
      number: 7,
      title: 'Diaspora wealth and trade',
      summary:
          'Education on host-country wealth and careful home-country investing.',
      educationOnly: true,
    ),
  ];

  static JourneyStageDef stageById(String id) =>
      stages.firstWhere((s) => s.id == id, orElse: () => stages.first);

  /// All catalog tasks; filter with [tasksFor].
  static final List<JourneyTaskDef> allTasks = [
    ..._stage1,
    ..._stage2,
    ..._stage3,
    ..._stage4,
    ..._stage5,
    ..._stage6Education,
    ..._stage7Education,
    ..._ngDestinationFoundation,
  ];

  static List<JourneyTaskDef> tasksFor({
    required MigrationPathway? pathway,
    Corridor? corridor,
    String? destinationCountry,
    Map<String, String> selectedTracks = const {},
  }) {
    return allTasks
        .where(
          (t) =>
              (FeatureFlags.advisors ||
                  t.kind != JourneyTaskKind.advisorCheckpoint) &&
              t.matchesPathway(pathway) &&
              t.matchesCorridor(corridor) &&
              t.matchesDestination(destinationCountry) &&
              t.matchesTracks(selectedTracks),
        )
        .toList();
  }

  /// Stage → step outline for the Journey companion. Lets it name a related
  /// step when a member drifts (never a fixed reply).
  static String processMapForCompanion({
    MigrationPathway? pathway,
    Corridor? corridor,
    String? destinationCountry,
  }) {
    final tasks = tasksFor(
      pathway: pathway,
      corridor: corridor,
      destinationCountry: destinationCountry,
    );
    final lines = <String>[];
    for (final stage in stages) {
      final titles = [
        for (final t in tasks)
          if (t.stageId == stage.id) t.title,
      ];
      if (titles.isEmpty) continue;
      lines.add('Stage ${stage.number} · ${stage.title}: ${titles.join('; ')}');
    }
    return lines.join('\n');
  }

  // —— Stage 1 ——
  static final _stage1 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's1-learn-overview',
      stageId: 'stage-1',
      title: 'How this journey works',
      openingWelcome:
          'Welcome to gudgide. I’m really glad to be part of your journey, '
          'whether you’re just starting to think about living abroad, already '
          'packing, or already living abroad. We’re with you at every step, '
          'from deciding to go to settling in and building a life there.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm you understand the stages ahead. Say what is still unclear — '
          'for example how firm your timeline is, or whether other destinations '
          'should be considered if they fit better.',
      openingAsk:
          'How firm is your timeline, and should we also consider other '
          'destinations if they fit better?',
      // Why: overview must not open the credential/salary interview.
      collectFields: ['timelineNote', 'openToOtherDestinations'],
      badgeOnVerify: 'Journey started',
    ),
    // Why: fraud + data hygiene before school apply / agent payments.
    const JourneyTaskDef(
      id: 's1-scam-visa-fraud',
      stageId: 'stage-1',
      title: 'Spot visa and document fraud',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Know the warning signs: anyone selling a visa, offering a guaranteed '
          'offer letter or admission letter, or asking you to bypass checks. Use '
          'only official sources and registered advisers, and report offers that '
          'look wrong.',
      openingAsk:
          'Has anyone offered you a visa, offer letter, or shortcut that sounded too good to be true?',
    ),
    const JourneyTaskDef(
      id: 's1-data-protection',
      stageId: 'stage-1',
      title: 'Keep your personal details safe',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Never post passport, phone, national ID or bank details in the community. Share documents only through your Journey vault or with official bodies, and report anyone who asks for them.',
      openingAsk:
          'Do you know which details you should never post in chat?',
    ),
    // Workers
    const JourneyTaskDef(
      id: 's1-workers-credential-audit',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Check your qualifications and salary',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your highest qualification, school or university, course and '
          'grade, current role and experience, pay (with currency), target job '
          'if you have one, English test score if you have one, and any '
          'professional registration.',
      openingAsk:
          'What is your highest qualification, and roughly what salary are you '
          'targeting?',
      collectFields: [
        'highestQualification',
        'institution',
        'course',
        'grade',
        'jobTitle',
        'yearsExperience',
        'salaryAmount',
        'salaryCurrency',
        'targetJob',
        'englishScore',
        'professionalBody',
      ],
    ),
    // Students
    const JourneyTaskDef(
      id: 's1-students-roi',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Check your course and career options',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your intended level and subject, any school shortlist, how you '
          'will fund study, career aim after graduation, and English score if '
          'you have one.',
      openingAsk:
          'What level and subject are you aiming for, and how will you fund study?',
      collectFields: [
        'highestQualification',
        'course',
        'institution',
        'fundingSource',
        'targetJob',
        'englishScore',
      ],
    ),
    const JourneyTaskDef(
      id: 's1-students-track',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Choose your study path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'study_track',
      setsTrackValue: 'high_demand',
      openingAsk: 'Which study path fits you best right now?',
    ),
    // Asylum
    const JourneyTaskDef(
      id: 's1-asylum-eligibility',
      stageId: 'stage-1',
      pathwayScope: 'asylum',
      title: 'Check your eligibility',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Share your situation at a pace that feels safe, what evidence you '
          'already have, and whether you need a legal referral.',
      openingAsk:
          'What feels safe to share about your situation, and do you need a '
          'legal referral?',
      collectFields: ['otherNote', 'timelineNote'],
    ),
    const JourneyTaskDef(
      id: 's1-asylum-track',
      stageId: 'stage-1',
      pathwayScope: 'asylum',
      title: 'Choose your claim path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'claim_track',
      setsTrackValue: 'in_country',
      openingAsk: 'Which claim path fits your situation best?',
    ),
    // Family
    const JourneyTaskDef(
      id: 's1-family-threshold',
      stageId: 'stage-1',
      pathwayScope: 'family',
      title: 'Check income and relationship proof',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your sponsor’s income, the proof of your relationship you hold, '
          'and any gaps.',
      openingAsk:
          'What sponsor income and relationship proof do you already have?',
      collectFields: [
        'salaryAmount',
        'salaryCurrency',
        'otherNote',
      ],
    ),
    const JourneyTaskDef(
      id: 's1-family-track',
      stageId: 'stage-1',
      pathwayScope: 'family',
      title: 'Choose your dependent path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'dependent_track',
      setsTrackValue: 'spouse',
      openingAsk: 'Which dependent path fits your family?',
    ),
    // Innovator
    const JourneyTaskDef(
      id: 's1-innovator-endorsement',
      stageId: 'stage-1',
      pathwayScope: 'innovator',
      title: 'Find the right endorsing body',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your business idea, stage, and any endorsing bodies you are considering. '
          'Compare each body’s criteria and fees on its own site, as they change.',
      openingAsk:
          'What is your business idea, and which endorsing bodies are you considering?',
      collectFields: ['otherNote', 'fundingSource', 'professionalBody'],
    ),
    const JourneyTaskDef(
      id: 's1-innovator-track',
      stageId: 'stage-1',
      pathwayScope: 'innovator',
      title: 'Choose your talent path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'talent_track',
      setsTrackValue: 'innovator_founder',
      openingAsk: 'Which talent path fits you best?',
    ),
    // Ancestry / YMS
    const JourneyTaskDef(
      id: 's1-ancestry-lineage',
      stageId: 'stage-1',
      pathwayScope: 'ancestryYms',
      title: 'Check your family tree or ballot status',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your lineage documents or Youth Mobility ballot status and '
          'what is still missing.',
      openingAsk:
          'Which lineage documents or Youth Mobility ballot results do you have, '
          'and what is still missing?',
      collectFields: ['otherNote', 'timelineNote'],
    ),
    const JourneyTaskDef(
      id: 's1-ancestry-track',
      stageId: 'stage-1',
      pathwayScope: 'ancestryYms',
      title: 'Choose your mobility path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'mobility_track',
      setsTrackValue: 'ancestry_settlement',
      openingAsk: 'Which mobility path are you following?',
    ),
    // British citizen / repatriation
    const JourneyTaskDef(
      id: 's1-citizen-british-passport',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Check your passport',
      kind: JourneyTaskKind.learn,
      learnBody:
          'If your British passport is expired or missing, or you need a '
          'Certificate of Entitlement, start that before booking flights. '
          'You already have the right to live here — skip visa checklists.',
      openingAsk:
          'Is your British passport valid, or do you still need a Certificate '
          'of Entitlement?',
      badgeOnVerify: 'British travel docs checked',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-relocation-priorities',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Choose your relocation plan',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'citizen_track',
      setsTrackValue: 'first_move',
      openingAsk: 'Are you moving to the UK for the first time, or returning?',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-first-move-plan',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'First-time movers',
      kind: JourneyTaskKind.submitText,
      trackKey: 'citizen_track',
      trackId: 'first_move',
      learnBody:
          'Cover documents, housing search, shipping, and when you want to fly.',
      openingAsk:
          'In what order will you handle documents, housing, shipping, and flights?',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-returning-plan',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Returning citizens',
      kind: JourneyTaskKind.submitText,
      trackKey: 'citizen_track',
      trackId: 'returning',
      learnBody:
          'Cover what you still have in the UK (NI, bank, GP, address history) '
          'and what needs reactivating.',
      openingAsk:
          'What UK accounts or records do you still have, and what needs '
          'reactivating?',
    ),
    // Temporary religious
    const JourneyTaskDef(
      id: 's1-religious-role',
      stageId: 'stage-1',
      pathwayScope: 'temporaryReligious',
      title: 'Check your role and sponsorship',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover your role, sponsor, and certificate status.',
      openingAsk:
          'What is your role, who is sponsoring you, and what is the '
          'certificate status?',
      collectFields: ['jobTitle', 'professionalBody', 'otherNote'],
    ),
    // Visitors
    const JourneyTaskDef(
      id: 's1-visitors-purpose',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Check your ties to home',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover why you are visiting and the ties that show you will return home.',
      openingAsk:
          'Why are you visiting, and what ties show you will return home?',
    ),
    const JourneyTaskDef(
      id: 's1-visitors-track',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Choose your visit path',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'visit_track',
      setsTrackValue: 'tourism',
      openingAsk: 'Is this visit for holiday, business, or medical care?',
    ),
    // Other
    const JourneyTaskDef(
      id: 's1-other-diagnostic',
      stageId: 'stage-1',
      pathwayScope: 'other',
      title: 'Find your path',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover your goal, constraints, and what you have already tried.',
      openingAsk:
          'What is your goal, what limits you, and what have you already tried?',
    ),
    const JourneyTaskDef(
      id: 's1-students-atas',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Check if you need an ATAS certificate',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check whether your course subject and level need an ATAS certificate. Check the current rule on GOV.UK. Ask your university if you are unsure.',
      openingAsk:
          'What course and level are you applying for, and has your university mentioned ATAS?',
    ),
    const JourneyTaskDef(
      id: 's1-workers-dbs',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Check criminal record certificate requirements',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Find out whether your target role needs a criminal record certificate, and whether it must cover countries you have lived in. Check the current rule on GOV.UK. Ask your employer too.',
      openingAsk:
          'Does your target role involve health, education, children or security work?',
    ),
    const JourneyTaskDef(
      id: 's1-students-school-apply',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Shortlist universities and track your offers',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'List your shortlisted universities, whether each is on the sponsor register, your application dates, and whether each offer is conditional or unconditional.',
      openingAsk:
          'Which universities have you shortlisted, and where is each application?',
      collectFields: ['course', 'institution', 'otherNote'],
    ),
    // Why: Worker-only in Stage 1. Students get sponsorship readiness in Stage 5
    // (`s5-students-sponsor-ready`) so study path is not framed as job search yet.
    const JourneyTaskDef(
      id: 's1-sponsorship-edge-profile',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Build a profile sponsors notice',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Update your LinkedIn and CV with real projects, results and leadership roles, and note competitions or portfolio work that match the jobs you want. Only include what you can evidence.',
      openingAsk:
          'Which projects or roles best show what you can do for a UK employer?',
    ),
    const JourneyTaskDef(
      id: 's1-ng-nin-passport-link',
      stageId: 'stage-1',
      corridorScope: 'nigeria',
      title: 'Match your NIN details to your passport',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Compare the name spelling and date of birth on your National Identity Number record with your passport. If they differ, plan the correction with the National Identity Management Commission before you apply for anything.',
      openingAsk:
          'Do the name and date of birth on your NIN record match your passport exactly?',
    ),
    const JourneyTaskDef(
      id: 's1-ng-certificates',
      stageId: 'stage-1',
      corridorScope: 'nigeria',
      title: 'Collect and verify your certificates',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen', 'visitors', 'asylum'],
      learnBody:
          'Gather your exam-board certificates, degree certificate and transcripts. Ask each issuer early how verification works and how long it takes, and keep certified copies.',
      openingAsk:
          'Which certificates do you already have, and which still need requesting?',
    ),
    // Why: thin pathway packs stay honest — shared spine + Chat for gaps.
    const JourneyTaskDef(
      id: 's1-chat-assisted-pathway',
      stageId: 'stage-1',
      title: 'How Chat helps on this pathway',
      kind: JourneyTaskKind.learn,
      excludedPathways: [
        'students',
        'workers',
        'family',
        'britishCitizen',
        'nigerianCitizen',
      ],
      learnBody:
          'Confirm they understand: Journey steps cover funding, documents, '
          'travel, and arrival. For Asylum, Visitor, Religious, Innovator, '
          'Ancestry/YMS, or Other edge cases, use Chat (and official sources) '
          'when a step is not catalogued. Never invent eligibility. Offer '
          'appActions chat.home when they want peer logistics.',
      openingAsk:
          'Shall we use Journey for the shared spine, and Chat when your case '
          'needs a route-specific answer?',
      badgeOnVerify: 'Chat-assisted pathway noted',
    ),
  ];

  // —— Stage 2 ——
  static final _stage2 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's2-learn-funding',
      stageId: 'stage-2',
      title: 'Funding and credentials briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Decide how you will pay for this move, and which English tests or '
          'professional papers you still need. Then make a budget or '
          'proof-of-funds plan and choose whether you can pay your own way or '
          'need longer savings and sponsorship help. Credential tasks follow '
          'your pathway.',
      openingAsk:
          'Do you have any questions about funding or credentials for this '
          'stage, or are you ready to continue?',
    ),
    const JourneyTaskDef(
      id: 's2-budget-calculator',
      stageId: 'stage-2',
      title: 'Relocation budget and savings calculator',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'funding_track',
      setsTrackValue: 'self_funded',
      openingAsk: 'Which funding option fits you best right now?',
    ),
    // Why: translations before PoF / funding evidence packs.
    const JourneyTaskDef(
      id: 's2-translations',
      stageId: 'stage-2',
      title: 'Check if you need certified translations',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'List any documents that are not in English (certificates, bank '
          'statements, civil records). If everything you will submit is already '
          'in English, confirm that — you do not need translations. Check the '
          'current rule on GOV.UK. Use a translator who can certify their work '
          'when you do need one.',
      openingAsk:
          'Do any of your key documents need an English translation, or are '
          'they already in English?',
    ),
    const JourneyTaskDef(
      id: 's2-funding-self',
      stageId: 'stage-2',
      title: 'Self-funded next steps checklist',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'self_funded',
      learnBody:
          'Write down the exam dates you need, the offer / application steps '
          'your pathway requires (course offer, CAS, CoS, or equivalent — '
          'whichever applies), any trusted agency help, and deadlines you must '
          'not miss. Stay on this pathway — do not pitch a different route.',
      openingAsk:
          'What exams, offer or sponsor steps, and deadlines will you take next '
          '— add dates where you have them?',
    ),
    const JourneyTaskDef(
      id: 's2-funding-capital',
      stageId: 'stage-2',
      title: 'Savings and sponsorship plan',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'capital_sponsorship',
      learnBody:
          'Write your savings targets, any grants you will apply for, and '
          'recruiter options you trust.',
      openingAsk:
          'What savings target, grants, and recruiter options are you planning?',
    ),
    const JourneyTaskDef(
      id: 's2-workers-english',
      stageId: 'stage-2',
      pathwayScope: 'workers',
      title: 'English test and registration plan',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'Credentials planned',
      learnBody:
          'Say which English test and registration you need, then upload your '
          'plan or proof.',
      openingAsk:
          'Which English test and registration do you need, and can you upload '
          'your plan or proof?',
    ),
    const JourneyTaskDef(
      id: 's2-students-pof',
      stageId: 'stage-2',
      pathwayScope: 'students',
      title: 'Tuition and proof-of-funds plan',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover tuition, living costs, and how your funds meet the 28-day rule.',
      openingAsk:
          'How will you cover tuition and living costs under the 28-day funds '
          'rule?',
    ),
    const JourneyTaskDef(
      id: 's2-asylum-evidence',
      stageId: 'stage-2',
      pathwayScope: 'asylum',
      title: 'Evidence timeline and personal statement',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Write your timeline and a draft of your personal statement.',
      openingAsk:
          'Can you share your timeline and a draft of your personal statement?',
    ),
    const JourneyTaskDef(
      id: 's2-family-maintenance',
      stageId: 'stage-2',
      pathwayScope: 'family',
      title: 'Living-together and money proof pack',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'List which living-together and money proofs you have, then upload '
          'them.',
      openingAsk:
          'Which living-together and money proofs do you have — can you upload '
          'them?',
    ),
    const JourneyTaskDef(
      id: 's2-innovator-deck',
      stageId: 'stage-2',
      pathwayScope: 'innovator',
      title: 'Pitch deck, business plan, and recommendation letters',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Summarise your deck and letters, then upload the pack.',
      openingAsk:
          'Can you summarise your deck and letters, then upload the pack?',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-tax-housing',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'UK tax residency and first housing plan',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover tax residency days, National Insurance, and how you will pay '
          'rent at first.',
      openingAsk:
          'What is your plan for tax residency days, National Insurance, and '
          'first months of rent?',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-shipping',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Shipping belongings and customs plan',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover shipping options and customs steps.',
      openingAsk:
          'Will you ship by sea or air, what will you leave behind, and what '
          'customs steps do you expect?',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-credit-transfer',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Credit history and first UK bank',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover how you will build credit and which UK bank you will open first.',
      openingAsk:
          'How will you build UK credit, and which bank will you open first?',
    ),
    const JourneyTaskDef(
      id: 's2-ancestry-funds',
      stageId: 'stage-2',
      pathwayScope: 'ancestryYms',
      title: 'Living funds and sponsor certificate check',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover your living funds and any sponsor certificate.',
      openingAsk:
          'What living funds do you have, and do you need a sponsor certificate?',
    ),
    const JourneyTaskDef(
      id: 's2-religious-funds',
      stageId: 'stage-2',
      pathwayScope: 'temporaryReligious',
      title: 'Living costs and sponsor support plan',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover living costs and how your sponsor will support you.',
      openingAsk:
          'What are your living costs, and how will your sponsor support you?',
    ),
    const JourneyTaskDef(
      id: 's2-visitors-bank',
      stageId: 'stage-2',
      pathwayScope: 'visitors',
      title: 'Bank statement check',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'Note recent large deposits, then upload statements for review.',
      openingAsk:
          'Have you had any large recent deposits, and can you upload your '
          'statements?',
    ),
    const JourneyTaskDef(
      id: 's2-other-funds',
      stageId: 'stage-2',
      pathwayScope: 'other',
      title: 'Funding and documents plan',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover funding and documents you already hold.',
      openingAsk:
          'What can you fund yourself, and which documents do you already hold?',
    ),
    const JourneyTaskDef(
      id: 's2-workers-salary-threshold',
      stageId: 'stage-2',
      pathwayScope: 'workers',
      title: 'Check the salary rules for your role',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Find the current salary threshold and going rate for your occupation, and compare them with your offer or target pay. Check the current rule on GOV.UK. Raise any gap early.',
      openingAsk:
          'What is the pay for the role you are targeting?',
    ),
    const JourneyTaskDef(
      id: 's2-students-maintenance-period',
      stageId: 'stage-2',
      pathwayScope: 'students',
      title: 'Plan when your funds must be held',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check the current amount, how long funds must be held, and the accepted statement format. Check the current rule on GOV.UK. Work back from your planned application date.',
      openingAsk:
          'When do you plan to apply, and where will the funds be held?',
    ),
    const JourneyTaskDef(
      id: 's2-sponsorship-grants',
      stageId: 'stage-2',
      title: 'Look for grants, scholarships and sponsorship',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'List government scholarships, NGO funding and sponsor options you may qualify for, with their deadlines and requirements. Be wary of anyone who asks for a fee to guarantee a grant.',
      openingAsk:
          'Which funding options have you looked at so far?',
    ),
  ];

  // —— Stage 3 ——
  static final _stage3 = <JourneyTaskDef>[
    // Why: submitText so Draft (next to Report) can host the dossier /
    // self-check text after the companion finishes with autofillText.
    // A learn briefing has no Draft.
    const JourneyTaskDef(
      id: 's3-learn-visa',
      stageId: 'stage-3',
      title: 'Visa filing and pre-departure briefing',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Assemble your dossier, run your pre-visa self-check, then '
          'plan TB tests, flights, and first-90-days cash. If processing or '
          'appointments slip for reasons outside your control, move calendar dates.',
      openingAsk:
          'What is still missing from your visa dossier or pre-departure plan?',
      collectFields: ['timelineNote', 'fundingSource', 'otherNote'],
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-citizen-learn-repatriation',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Citizen repatriation pre-departure briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm British passport or Certificate of Entitlement for current '
          'border rules, finalise shipping, book flights, and land with enough '
          'cash. Skip CoS, CAS, and IHS checklists — Right of Abode already '
          'covers entry.',
    ),
    const JourneyTaskDef(
      id: 's3-workers-cos',
      stageId: 'stage-3',
      pathwayScope: 'workers',
      title: 'CoS verification and visa dossier',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'Check the CoS reference number, sponsor licence and salary against your '
          'job offer, list anything that does not match, then upload your dossier.',
    ),
    const JourneyTaskDef(
      id: 's3-students-cas',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'CAS shield and credibility interview prep',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover CAS details, then practise answers to likely credibility '
          'questions out loud, as in a mock interview.',
    ),
    const JourneyTaskDef(
      id: 's3-asylum-interview',
      stageId: 'stage-3',
      pathwayScope: 'asylum',
      title: 'Screening interview prep and arrival rights briefing',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Prepare rights and screening watch-fors, then instruct them to reply '
          'with the interview date when they have it. Calendar it, state the '
          'default ~2-day remind, ask preferred remind time; invite stuck-help. '
          'If the date is already booked/done, acknowledge — do not re-ask.',
      openingAsk:
          'Do you already have a screening or interview date, or shall we prep what to expect first?',
    ),
    const JourneyTaskDef(
      id: 's3-family-ihs',
      stageId: 'stage-3',
      pathwayScope: 'family',
      title: 'IHS and biometrics submission pack',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'Prepare IHS and biometrics watch-fors; instruct them to complete the '
          'official flow and reply with the biometrics date (stuck-help if needed), '
          'then calendar + default ~2-day remind + preferred remind ask, then '
          'upload the pack. If biometrics is already booked/done, skip re-book.',
      openingAsk:
          'Have you paid IHS yet, and do you have a biometrics appointment date?',
    ),
    const JourneyTaskDef(
      id: 's3-innovator-file',
      stageId: 'stage-3',
      pathwayScope: 'innovator',
      title: 'Endorsement application and visa filing',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Cover filing order, then upload your application pack.',
    ),
    const JourneyTaskDef(
      id: 's3-ancestry-entry',
      stageId: 'stage-3',
      pathwayScope: 'ancestryYms',
      title: 'Entry clearance and switching strategy',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover entry clearance and any switch plan.',
    ),
    const JourneyTaskDef(
      id: 's3-citizen-travel-pack',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Travel pack: British passport, shipping, and arrival cash',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Cover passport, shipping, and cash, then upload your travel pack.',
    ),
    const JourneyTaskDef(
      id: 's3-citizen-advisor-logistics',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Advisor checkpoint: citizen logistics audit',
      kind: JourneyTaskKind.advisorCheckpoint,
      badgeOnVerify: 'Citizen logistics advisor booked',
    ),
    const JourneyTaskDef(
      id: 's3-religious-entry',
      stageId: 'stage-3',
      pathwayScope: 'temporaryReligious',
      title: 'Entry clearance pack',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'List clearance documents, then upload your pack.',
    ),
    const JourneyTaskDef(
      id: 's3-visitors-border',
      stageId: 'stage-3',
      pathwayScope: 'visitors',
      title: 'Biometrics and border officer Q&A prep',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Prepare border Q&A and biometrics watch-fors. If biometrics is required, '
          'instruct them to book officially and reply with the date (stuck-help '
          'invite), then calendar + default ~2-day remind + preferred remind ask; '
          'otherwise confirm not required and practise itinerary-matched answers. '
          'If already booked/done, do not re-ask to book.',
      openingAsk:
          'Is biometrics required for your visit, and have you practised your border answers?',
    ),
    const JourneyTaskDef(
      id: 's3-other-dossier',
      stageId: 'stage-3',
      pathwayScope: 'other',
      title: 'Application dossier stub',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'List what belongs in the dossier, then upload files.',
    ),
    const JourneyTaskDef(
      id: 's3-advisor-previsa',
      stageId: 'stage-3',
      title: 'Advisor checkpoint: pre-visa audit',
      kind: JourneyTaskKind.advisorCheckpoint,
      badgeOnVerify: 'Pre-visa advisor booked',
      excludedPathways: ['britishCitizen'],
    ),
    // Why: dependency order — TB/VAC/vault → visa decision → pre-travel →
    // housing → scam/lease → FX/cash → move-in → flights. Legacy
    // `s3-landing-plan` / `s3-citizen-landing-plan` promote onto flights + cash.
    const JourneyTaskDef(
      id: 's3-tb-test',
      stageId: 'stage-3',
      title: 'Book your TB test if required',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen', 'visitors'],
      badgeOnVerify: 'TB test booked',
      learnBody:
          'Prepare: check whether you need a TB test on the current GOV.UK rule, '
          'and note clinic list, lead time, and certificate validity. Then instruct '
          'them to book an approved clinic and reply with the appointment date and '
          'time (or say they are not required); invite stuck-help if the official '
          'page confuses them. Calendar the booking, state the default ~2-day '
          'reminder datetime, ask their preferred remind time, then complete. If '
          'tb_test is already booked/done, acknowledge — do not re-ask to book.',
      openingAsk:
          'Shall we check whether you need a TB test — then I will ask you to book and send me the date (and you can reply here if you get stuck)?',
    ),
    const JourneyTaskDef(
      id: 's3-ng-visa-appointment',
      stageId: 'stage-3',
      corridorScope: 'nigeria',
      title: 'Prepare for your visa biometrics appointment',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      // Why: date alone is not enough — members must confirm the full VAC
      // bring-pack (incl. TB cert when required) and calendar + preferred
      // remind before this briefing can complete. Already-booked skips re-book.
      learnBody:
          'Book your biometrics appointment at a UK visa application centre in '
          'Nigeria on the official booking site only, then reply with the date '
          'and time (stuck-help invite if the site confuses them). After the '
          'date is locked: list the FULL bring-pack for their route — original '
          'passport, printed appointment confirmation letter, the UKVI document '
          'checklist / supporting papers for THIS pathway, and the TB certificate '
          'when a TB test was required (or when tb_test is booked/done on the '
          'logistics plan). Ask them to confirm each item is ready to take. '
          'Calendar the appointment with a critical Workspace event, state the '
          'default ~2-day reminder datetime, ask which remind date/time they '
          'prefer, then complete. If vac_biometrics is already booked/done, skip '
          're-book and only finish pack / calendar / remind if still needed. '
          'Never close on the date alone or after a partial pack that omits TB '
          'when it applies.',
      openingAsk:
          'Have you booked your biometrics appointment — and once you have the '
          'date, shall we check every document you must bring (including TB if '
          'required) and set the calendar reminder (you can reply here if stuck)?',
    ),
    const JourneyTaskDef(
      id: 's3-scam-documents',
      stageId: 'stage-3',
      title: 'Check your agents and documents are genuine',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Verify that any agent, sponsor, university contact, or recruiter is '
          'registered and real before you pay or send documents. Upfront-fee '
          'scams often sell fake offer letters, CAS/CoS shortcuts, or “guaranteed” '
          'visa results.',
      openingAsk:
          'Has anyone asked you to pay for an offer letter, visa shortcut, or sponsorship?',
    ),
    // Why: Journey uploads already bridge into Documents quietly — members still
    // need an explicit vault check so nothing important stays only on a phone.
    const JourneyTaskDef(
      id: 's3-documents-vault',
      stageId: 'stage-3',
      destinationScope: 'all',
      title: 'Save your papers in Documents',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Documents vault confirmed',
      learnBody:
          'Steer them to Workspace → Documents (give an appActions chip with '
          'target workspace.documents, label like "Open Documents"). Ask them '
          'to open the vault, add any missing high-value papers for THEIR '
          'pathway (passport, visa/BRP or entry evidence, TB if required, '
          'pathway documents such as CAS or CoS only when that route uses them, '
          'credentials, housing proofs — whatever applies), and keep copies '
          'there rather than only in chat or a phone gallery. Say "credentials" '
          'for diplomas, certificates, and exam slips — never name the school '
          'or brand (do not say Aptech or similar). Do not complete this step '
          'until they clearly confirm that their important documents are saved '
          'digitally in Documents. Capture that confirmation in otherNote '
          '(short quote is fine). If something is still missing, help them name '
          'it and send them back to Documents before confirming.',
      openingAsk:
          'Shall we open Documents together and confirm every important paper '
          'is saved digitally there?',
      collectFields: ['otherNote'],
    ),
    // Why: housing deposits before a visa decision is how people lose money —
    // gate search after TB + biometrics/interview outcome (not “filing in motion”).
    const JourneyTaskDef(
      id: 's3-visa-decision',
      stageId: 'stage-3',
      title: 'Confirm visa interview and decision',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Visa decision recorded',
      excludedPathways: ['britishCitizen', 'asylum'],
      learnBody:
          'After TB (if required) and your biometrics or credibility interview: '
          'confirm you attended, then record the outcome — granted, refused, or '
          'still waiting with any date the official channel gave you. Only when '
          'the decision is granted (or they clearly choose to proceed at their '
          'own risk while waiting) should they move to school/employer '
          'pre-travel checklists and housing search. Do not invent processing '
          'times. Point to the official visa account / decision letter. Asylum '
          'routes use their own screening step instead.',
      openingAsk:
          'Have you finished biometrics or the visa interview — and what is the '
          'decision status (granted, refused, or still waiting)?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    // Why: pathway-scoped pre-travel after visa decision — never school/job
    // slash titles. Shared `s3-purpose-prep` stays for settle / other routes.
    const JourneyTaskDef(
      id: 's3-students-purpose-prep',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'Meet school pre-travel requirements',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-travel checklist done',
      learnBody:
          'After the visa interview/decision step: work through the school’s '
          'pre-travel / pre-arrival requirements — enrolment, orientation, '
          'induction, campus card, what to bring, and any halls windows the uni '
          'lists. Capture dates in Draft and calendar; do not invent fee '
          'thresholds. Do not hunt private housing or book flights yet. Do not '
          'pitch employment start dates — this is the Student pathway.',
      openingAsk:
          'What does your school still require before travel — and what are '
          'your enrolment / orientation dates?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-workers-purpose-prep',
      stageId: 'stage-3',
      pathwayScope: 'workers',
      title: 'Meet employer pre-travel requirements',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-travel checklist done',
      learnBody:
          'After the visa interview/decision step: lock the employment '
          'pre-travel plan — start date, first-week location, onboarding docs, '
          'and whether short temporary housing is needed until first pay. '
          'Capture dates in Draft and calendar; do not invent fee thresholds. '
          'Do not hunt housing or book flights yet.',
      openingAsk:
          'What does your employer still need before you travel — and what is '
          'your job start date / first-week location?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-family-purpose-prep',
      stageId: 'stage-3',
      pathwayScope: 'family',
      title: 'Meet family pre-travel requirements',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-travel checklist done',
      learnBody:
          'After the visa interview/decision step: lock the family pre-travel '
          'plan — arrival timing and school term dates for children when '
          'relevant. Capture dates in Draft and calendar; do not invent fee '
          'thresholds. Do not hunt housing or book flights yet.',
      openingAsk:
          'What still needs confirming before the family travels — arrival '
          'timing and any school dates?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-purpose-prep',
      stageId: 'stage-3',
      title: 'Meet settle pre-travel requirements',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-travel checklist done',
      excludedPathways: ['students', 'workers', 'family'],
      learnBody:
          'After the visa interview/decision step (or citizen travel prep): '
          'lock settle priorities for the first weeks before hunting housing or '
          'flights. Capture dates in Draft and calendar; do not invent fee '
          'thresholds. Do not book a flight yet.',
      openingAsk:
          'What settle steps remain before travel — and what are your start dates?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    // Why: advance-fee fraud hits during search — gate the checklist BEFORE
    // pathway housing-search so members are briefed before deposit pressure.
    const JourneyTaskDef(
      id: 's3-scam-housing',
      stageId: 'stage-3',
      title: 'Safe housing search from abroad',
      kind: JourneyTaskKind.learn,
      badgeOnVerify: 'Housing scam checklist done',
      learnBody:
          'Before you start hunting rooms — and before any holding deposit, '
          'rent, or “reservation” fee: never pay until you or a trusted person '
          'in the UK has verified the property (university, employer, '
          'friend/relative, or a confirmed viewing / verified video tour with a '
          'real agent). Prefer halls or known hostels for first nights when '
          'unsure. Refuse Western Union / money-transfer receipts, crypto, and '
          'urgent “send now or lose it” pressure. Ask for the tenancy agreement '
          'and safety certificates; check the agent is genuine (redress scheme / '
          'official site) before money moves. Point to Action Fraud / Shelter '
          'student renting-scam guidance and current GOV.UK deposit rules — '
          'never invent fee caps. This is logistics safety — not a housing '
          'marketplace or legal advice.',
      openingAsk:
          'Has anyone asked you to pay a deposit or reservation fee before a '
          'verified viewing — and who will check the property if you are abroad?',
    ),
    const JourneyTaskDef(
      id: 's3-students-housing-search',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'Find halls or first student housing',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      learnBody:
          'Only after visa decision, school pre-travel requirements, and the '
          'overseas housing-scam checklist: help them search for university '
          'halls, a known hostel, or a first private place that matches '
          'enrolment dates and budget. Prefer halls or verified hostels for the '
          'first nights when unsure. Never pay a deposit before a verified '
          'viewing or a written offer from a real landlord / agent — and never '
          'before a granted decision unless they explicitly accept that risk. '
          'Shortlist options, note lead times, and only then move toward a '
          'written available-from date on the next step. No Meet & Greet or '
          'partner listings in this build.',
      openingAsk:
          'Where are you looking for first housing — halls, hostel, or private '
          '— and what is still not confirmed?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-workers-housing-search',
      stageId: 'stage-3',
      pathwayScope: 'workers',
      title: 'Find first housing near work',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      learnBody:
          'Only after visa decision, employer pre-travel requirements, and the '
          'overseas housing-scam checklist: help them search for a hostel or '
          'first private place that matches the job start date, commute, and '
          'budget. Short temporary housing until first pay is fine when needed. '
          'Never pay a deposit before a verified viewing or a written offer '
          'from a real landlord / agent — and never before a granted decision '
          'unless they explicitly accept that risk. Shortlist options, note '
          'lead times, and only then move toward a written available-from date '
          'on the next step. No Meet & Greet or partner listings in this build.',
      openingAsk:
          'Where are you looking for first housing near work — hostel or '
          'private — and what is still not confirmed?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-housing-search',
      stageId: 'stage-3',
      title: 'Find your first housing',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      excludedPathways: ['students', 'workers'],
      learnBody:
          'Only after visa decision, pre-travel requirements, and the overseas '
          'housing-scam checklist: help them search for a hostel or first '
          'private place that matches their start dates and budget. Never pay a '
          'deposit before a verified viewing or a written offer from a real '
          'landlord / agent — and never before a granted decision unless they '
          'explicitly accept that risk. Shortlist options, note lead times, and '
          'only then move toward a written available-from date on the next '
          'step. No Meet & Greet or partner listings in this build.',
      openingAsk:
          'Where are you looking for first housing — hostel or private — and '
          'what is still not confirmed?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
    ),
    // Why: AI red-flags + right-to-rent readiness before FX/deposit and
    // move-in lock — Stage 4 is too late for overseas signers (id is s3-*).
    const JourneyTaskDef(
      id: 's3-housing-lease',
      stageId: 'stage-3',
      title: 'Get written terms for AI red-flag check',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'Written terms checked',
      learnBody:
          'Ask them for the actual written terms they are being asked to accept '
          '(draft AST / tenancy, offer + proposed clauses, or holding-deposit '
          'terms from the real landlord or agent) — not a random sample template. '
          'Attach from Reply here (paperclip) or Workspace → Documents → Housing '
          'lease / tenancy (filing slot only — not proof the file is a lease). '
          'When they say it is uploaded — or the vault already has the file — '
          'open-read with analyse_workspace_document mode=understand: identify '
          'from content (Gemini-style freedom), share reading, name wrong-type '
          'paperwork and still ask for the agreement (no stageComplete on '
          'application-only), or give Path A red-flag feedback when '
          'isWrittenTerms=true (assistive only — not legal advice; never say '
          'they should or should not sign; no review button). Also cover '
          'right-to-rent before they sign or pay: landlords may ask for a share '
          'code / eVisa evidence or passport — point to current GOV.UK '
          'right-to-rent and view-and-prove pages; Stage 4 digital-status '
          'confirms setup after arrival. Halls / hostel with no private '
          'tenancy: confirm that in Draft instead of inventing a file. Do NOT '
          'pitch paid advisers or that “the team will approve your lease.” If '
          'they clearly ask for a human check or sound stuck getting someone to '
          'look at it, point once to Lounge → Private AI for Path A support '
          '(how Documents work, what to ask, official GOV.UK / Shelter links) — '
          'staff may reply there; that is support, not legal sign-off. Then '
          'note concerns in Draft.',
      openingAsk:
          'Do you have the real written terms you are being asked to sign or '
          'pay against — and can you produce right-to-rent evidence (share code '
          '/ passport) if asked — or are you in halls/hostel with no private '
          'lease?',
      collectFields: ['otherNote'],
    ),
    // Why: FX buffer before any large GBP send (deposit/rent) — before the
    // deposit-protection brief and landing-cash budget.
    const JourneyTaskDef(
      id: 's3-fx-transfer',
      stageId: 'stage-3',
      title: 'Protect money from exchange-rate swings',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'FX plan set',
      learnBody:
          'Build an FX / transfer plan (Draft) before locking housing deposits or '
          'flights. Cover: (1) today’s rough GBP need vs home-currency funds; '
          '(2) risk that rates move against them over months of waiting; (3) '
          'options — keep a contingency buffer sized for a worse rate, convert / '
          'transfer earlier in tranches via a regulated provider, or a mix; '
          '(4) fees vs rate, and avoiding unregulated “best rate” touts; '
          '(5) what stays in home currency until nearer travel. Use THEIR '
          'numbers; never invent official thresholds. Point to comparing '
          'regulated providers — do not pick a brand for them. Next: deposit '
          'protection know-how, then the cash-budget step.',
      openingAsk:
          'How will you handle exchange-rate risk if the wait runs for months — buffer, earlier transfer, or both?',
      collectFields: ['fundingSource', 'otherNote'],
    ),
    // Why: members must know approved schemes / prescribed info BEFORE paying
    // holding deposit or first rent — Stage 4 confirmation is too late to learn.
    const JourneyTaskDef(
      id: 's3-deposit-protection',
      stageId: 'stage-3',
      title: 'Know deposit protection before you pay',
      kind: JourneyTaskKind.learn,
      badgeOnVerify: 'Deposit protection briefed',
      learnBody:
          'After your FX plan and before any holding deposit, tenancy deposit, '
          'or first rent payment: learn that UK AST deposits must go into an '
          'approved protection scheme and you must get the scheme details '
          '(prescribed information). Ask the landlord/agent which scheme they '
          'use and when you will get the paperwork — refuse pressure to pay '
          'cash with no scheme named. Halls / hostel / no private deposit: '
          'confirm that so protection does not apply. Point to current GOV.UK '
          'tenancy-deposit-protection pages — never invent scheme names as a '
          'recommendation list or fee caps. This is know-before-you-pay '
          'logistics — not a second lease red-flag review. Stage 4 only '
          'confirms you actually received scheme details after money moved.',
      openingAsk:
          'Before you pay any deposit or first rent — do you know which '
          'approved protection scheme will hold it, or are you in halls / with '
          'no private deposit?',
    ),
    const JourneyTaskDef(
      id: 's3-landing-cash',
      stageId: 'stage-3',
      title: '90-day landing cash plan',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Landing cash planned',
      learnBody:
          'Build a first-90-days cash plan (Draft) that already includes the FX '
          'buffer or transfer plan and deposit-protection know-how from the '
          'previous steps. Cover cash lines — rent/deposit or first housing, '
          'food, SIM, toiletries, emergency float, one temporary night if keys '
          'slip, and the FX contingency so a weaker rate does not leave them '
          'short. Match extras to THEIR pathway (e.g. orientation / campus card '
          'on Student; first-week commute on Worker) without pitching another '
          'pathway. Watch-fors — deposit before verified viewing. '
          'Airport→housing routing comes later (Citymapper / Tube). Do NOT '
          're-list TB/VAC/visa appointments that are already booked or done. No '
          'Meet & Greet / partner products.',
      openingAsk:
          'With your FX plan in mind, how are you sizing the first weeks of cash — rent, food, SIM, emergency float, and rate buffer?',
    ),
    const JourneyTaskDef(
      id: 's3-housing-move-in',
      stageId: 'stage-3',
      title: 'Confirm housing move-in date',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Move-in date set',
      learnBody:
          'Only after the overseas scam checklist, housing search, written-terms '
          'AI check (or halls skip), and cash/FX are realistic: get the house, '
          'halls, or hostel available-from / move-in (or check-in) date in '
          'writing. Prefer landing about one or two days after that date so keys '
          'or check-in are ready — not the night before. Note who meets you or '
          'how you collect keys, early/late check-in fees, and a backup night if '
          'keys slip. Reply with the date for the calendar (default ~2-day remind '
          '+ ask preferred remind time). If the move-in date is already set, '
          'acknowledge — do not re-ask. Do not invent Meet & Greet or partner '
          'pickup products.',
      openingAsk:
          'Now that housing is lined up, what is the written available-from / move-in date?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-flights-book',
      stageId: 'stage-3',
      title: 'Book your flight',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Flight booked',
      learnBody:
          'Book only after move-in / available-from is confirmed. Time the flight '
          'to land about one or two days after keys or check-in open — not the '
          'night before. Prepare briefly on flight timing vs housing, then instruct '
          'them to book or hold and reply with the travel date or booking reference '
          '(stuck-help invite), then calendar with default ~2-day remind + ask '
          'preferred remind time. If flight is already booked/done, acknowledge — '
          'do not re-ask to book. Do NOT re-ask to book a TB test or VAC — '
          'those belong on earlier appointment steps (already CLOSED if verified). '
          'Check baggage allowance against what they will carry on Tube/bus later.',
      openingAsk:
          'Have you booked or held a flight that lands about one or two days after your move-in date? (Reply here if you get stuck booking.)',
    ),
    const JourneyTaskDef(
      id: 's3-travel-day',
      stageId: 'stage-3',
      title: 'Travel-day pack and landing float',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Travel day ready',
      learnBody:
          'Co-write a travel-day checklist (Draft): passport / visa evidence, '
          'housing address and host contact, flight booking, charged phone + '
          'power bank, Citymapper or TfL Go already installed, contactless or '
          'debit card for transit (not only cash), small landing cash float, '
          'medicines, and a printed or offline copy of the airport→housing '
          'route. Remind them black cabs and touts are expensive — the next '
          'step locks the Tube/bus plan. No Meet & Greet products.',
      openingAsk:
          'What is still missing from your travel-day pack — documents, phone power, contactless, or landing cash float?',
      collectFields: ['otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-airport-transit',
      stageId: 'stage-3',
      title: 'Airport to housing on Tube or bus',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Transit route ready',
      learnBody:
          'Before you fly, download Citymapper (or TfL Go). Plan the door-to-door '
          'route from your arrival airport to the house or hostel with luggage — '
          'prefer Tube, Elizabeth line, Overground, National Rail, or coach; use '
          'contactless or Oyster. Avoid black cabs, airport touts, and unmetered '
          '“taxi” offers. Reply when the app is installed and you have a saved or '
          'screenshot route (or a clear written plan). No Meet & Greet / paid '
          'partner pickup in this build.',
      openingAsk:
          'Have you installed Citymapper (or TfL Go) and planned the Tube or bus route to your housing?',
      collectFields: ['otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-confirm-arrived',
      stageId: 'stage-3',
      title: 'Mark arrived after you reach housing',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Arrived',
      learnBody:
          'This is the last Stage 3 step. After your flight, follow the Citymapper '
          '/ transit plan to the house or hostel on Tube or bus — not a black cab. '
          'When you have landed and reached housing (or your booked first night), '
          'confirm that clearly in Draft or chat. Completing this marks you as '
          'arrived and opens Stage 4.',
      openingAsk:
          'Have you landed and reached your housing or hostel — ready to mark arrived?',
      collectFields: ['otherNote'],
    ),
  ];

  // —— Stage 4 (shared) ——
  // Day-one cluster first (mobile → move-in → utilities → council tax →
  // tenancy confirm → in-UK scam), then GP/bank, then optional settle.
  static final _stage4 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's4-learn-arrival',
      stageId: 'stage-4',
      title: 'First 90 days briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You marked arrived at the end of Stage 3. Day-one first: UK number, '
          'move-in pack (inventory/meters), utilities, Council Tax, and deposit '
          'scheme confirmation — then digital status confirm, GP, and bank. '
          'Overseas housing safety, written-terms AI, and deposit know-how were '
          'Stage 3. Check high-stakes documents against official guidance. If '
          'landlords or the NHS delay you, move calendar dates.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-citizen-learn-arrival',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'Citizen first 90 days briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You marked arrived at the end of Stage 3. Day-one first: UK number, '
          'move-in pack, utilities, Council Tax, then NI, GP, and bank. '
          'Overseas housing safety and written-terms AI were Stage 3. Check '
          'high-stakes contracts against official guidance.',
    ),
    const JourneyTaskDef(
      id: 's4-arrival-track',
      stageId: 'stage-4',
      title: 'Choose arrival track: solo vs family',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'arrival_track',
      setsTrackValue: 'solo',
    ),
    const JourneyTaskDef(
      id: 's4-students-campus-first',
      stageId: 'stage-4',
      pathwayScope: 'students',
      title: 'Campus settle and first-week essentials',
      kind: JourneyTaskKind.learn,
      // Why: first-week campus logistics — early Stage 4, not after optional settle.
      learnBody:
          'Stage 3 already covered housing search, overseas scam safety, and '
          'written-terms AI. Now that you have arrived: confirm which campus '
          'building or address is your base this week, then list first-week '
          'essentials (student ID / campus card, bank intro letter, GP, UK '
          'number). Point new in-UK offer scams to the scam-refresh step; '
          'deposit know-how was Stage 3 — scheme confirmation is tenancy-rights. '
          'Check current housing rights on GOV.UK. Logistics help only — not a '
          'housing marketplace or lease review.',
      openingAsk:
          'Which campus building or address is your base this week — and do you '
          'have student ID, bank intro letter, and GP next steps listed?',
    ),
    const JourneyTaskDef(
      id: 's4-mobile-phone',
      stageId: 'stage-4',
      title: 'Get a UK mobile number',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Get a UK number early — banking OTP, GP texts, landlords, and job '
          'apps need it in week one. Compare pay-as-you-go and contract options '
          'and start with the one you can set up fastest.',
      openingAsk:
          'Do you have a UK number yet?',
    ),
    const JourneyTaskDef(
      id: 's4-digital-status',
      stageId: 'stage-4',
      title: 'Digital status and ID setup',
      kind: JourneyTaskKind.submitText,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Confirm eVisa / view-and-prove and that you can generate a share code. '
          'Stage 3 lease already covered right-to-rent readiness before signing — '
          'this step confirms post-arrival digital status works.',
    ),
    const JourneyTaskDef(
      id: 's4-citizen-ni-id',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'National Insurance and citizen ID setup',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover reclaiming or applying for NI.',
    ),
    // Why: formal written-terms AI review moved to Stage 3 `s3-housing-lease`.
    // Day-of-keys pack leads settle — before GP/bank apps that can wait hours.
    const JourneyTaskDef(
      id: 's4-housing',
      stageId: 'stage-4',
      title: 'Move-in day pack',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Move-in pack ready',
      learnBody:
          'Written-terms AI review already happened on Stage 3. Now that you '
          'have keys (or halls check-in): urge them to capture dated inventory '
          'photos (and short video if useful) and meter shots now. Prefer '
          'attach from Reply here (paperclip) into Documents so you can verify; '
          'if they decline upload, accept a clear confirmation. Confirm who '
          'holds keys and the landlord/agent contact, and which bills start '
          'today. Next steps cover utilities and deposit-scheme confirmation. '
          'Path A logistics only — not legal advice. Draft is a short summary '
          'helper after attach or confirm.',
      openingAsk:
          'Can you capture inventory photos or a short video and meter shots '
          'now — attach from Reply here if you can, or confirm clearly here?',
      collectFields: ['otherNote'],
    ),
    const JourneyTaskDef(
      id: 's4-utilities',
      stageId: 'stage-4',
      title: 'Check utilities and broadband',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Right after move-in: take meter readings on day one when meters are '
          'your responsibility. Find out which suppliers serve your address, '
          'and open or transfer each account you need — or confirm which bills '
          '(and broadband) are already included in rent or halls.',
      openingAsk:
          'Which utilities are included in your rent or halls, and which do you '
          'still need to open?',
    ),
    const JourneyTaskDef(
      id: 's4-council-tax',
      stageId: 'stage-4',
      title: 'Check Council Tax for your address',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm whether you must register for Council Tax at this address, '
          'or whether a full-time student exemption applies, or whether your '
          'landlord, halls, or all-inclusive rent already covers it. Check the '
          'current rule on GOV.UK — do not invent fees or exemptions.',
      openingAsk:
          'For this address, do you need to register for Council Tax, claim a '
          'student exemption, or does landlord/halls already cover it?',
    ),
    const JourneyTaskDef(
      id: 's4-tenancy-rights',
      stageId: 'stage-4',
      title: 'Confirm deposit scheme and tenancy rights',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Stage 3 already covered written-terms AI, right-to-rent readiness, '
          'and deposit-protection know-how before pay. Now — soon after keys — '
          'confirm you received the scheme details (prescribed information) '
          'after the deposit moved — or confirm halls / no deposit / no private '
          'tenancy so protection does not apply. Also cover notice rules and '
          'where to get help. Check the current rule on GOV.UK — this is '
          'confirmation + rights, not the first time they learn about deposit '
          'protection or right-to-rent, and not a second lease red-flag review.',
      openingAsk:
          'Have you received your deposit-scheme details, or are you in halls / '
          'with no deposit / no private tenancy?',
    ),
    const JourneyTaskDef(
      id: 's4-scam-housing-job',
      stageId: 'stage-4',
      title: 'Avoid housing and job scams after arrival',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You already covered overseas search safety on Stage 3. Week one in '
          'the UK: for any new housing or job offer, never pay a deposit or send '
          'ID before you have seen a property in person or on a verified video '
          'call with a real agent/landlord. Treat work-from-home offers that '
          'ask for money or your passport as scams, and report them. Point to '
          'Action Fraud / GOV.UK where useful — never invent fees.',
      openingAsk:
          'Has anyone in the UK asked you to pay before a viewing, or sent a job '
          'offer that felt odd?',
    ),
    const JourneyTaskDef(
      id: 's4-healthcare',
      stageId: 'stage-4',
      title: 'Primary healthcare registration',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover GP registration and any insurance.',
    ),
    const JourneyTaskDef(
      id: 's4-financial-rails',
      stageId: 'stage-4',
      title: 'Financial rails: bank account and tax ID',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover bank and tax ID progress. A UK number helps with OTP. If you '
          'have no fixed address yet, ask about accounts that accept an '
          'introduction letter from your university or employer with your '
          'passport and eVisa details.',
    ),
    const JourneyTaskDef(
      id: 's4-citizen-electoral-roll',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'Electoral roll and proof-of-address pack',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover electoral roll and proof of address.',
    ),
    const JourneyTaskDef(
      id: 's4-family-school',
      stageId: 'stage-4',
      title: 'School placement and childcare accounts',
      kind: JourneyTaskKind.submitText,
      trackKey: 'arrival_track',
      trackId: 'family',
      learnBody:
          'Cover school and childcare when you have school-age children or need '
          'childcare. If nobody needs a school place or childcare yet, confirm '
          'that clearly so this step can complete.',
      openingAsk:
          'Do you need a school place or childcare, or is that not needed yet?',
    ),
    const JourneyTaskDef(
      id: 's4-advisor-lease',
      stageId: 'stage-4',
      title: 'Advisor checkpoint: lease or job contract review',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
    const JourneyTaskDef(
      id: 's4-tv-licence',
      stageId: 'stage-4',
      title: 'Check if you need a TV Licence',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check the current TV Licensing rules, including shared houses with separate tenancies and student halls.',
      openingAsk:
          'Do you watch live TV or BBC iPlayer at your address?',
    ),
    const JourneyTaskDef(
      id: 's4-driving-licence',
      stageId: 'stage-4',
      title: 'Check driving licence rules',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check the rules for your licence: whether you can exchange it, how '
          'long you can drive on it, and when you must take UK tests — or '
          'confirm you will not drive yet. Check the current rule on GOV.UK.',
      openingAsk:
          'Will you drive in the UK soon, and which country issued your licence?',
    ),
    const JourneyTaskDef(
      id: 's4-dentist',
      stageId: 'stage-4',
      title: 'Check dentist registration',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Search for NHS practices taking new patients and call several, or '
          'confirm you already have cover / will use private care / are '
          'deferring for now. Ask about waiting times and costs, and about '
          'urgent care in the meantime.',
      openingAsk:
          'Have you found an NHS dentist, deferred for now, or already have cover?',
    ),
    const JourneyTaskDef(
      id: 's4-scam-remittance',
      stageId: 'stage-4',
      title: 'Avoid money transfer and investment scams',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Spot transfer and investment scams: crypto offers, off-book rates, '
          'and urgent loans. Use only regulated channels — you will compare '
          'specific providers later in Stage 6, so do not lock a brand here. '
          'Report anything that felt unsafe.',
      openingAsk:
          'Have you been offered a way to send or grow money that sounded too good?',
    ),
  ];

  // —— Stage 5 (shared) ——
  static final _stage5 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's5-learn-career',
      stageId: 'stage-5',
      title: 'Career acceleration briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Localise your CV, complete licence conversion where needed, build '
          'credit carefully, and fix emergency tax codes. Side hustles must '
          'stay within visa rules.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's5-citizen-learn-career',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Citizen career and tax briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Localise your CV for UK recruiters, complete any licence conversion, '
          'build credit, and fix emergency tax codes. Self-employment is '
          'allowed — keep clean records for HMRC.',
    ),
    const JourneyTaskDef(
      id: 's5-career-track',
      stageId: 'stage-5',
      title: 'Choose career track',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'career_track',
      setsTrackValue: 'corporate_clinical',
    ),
    const JourneyTaskDef(
      id: 's5-cv',
      stageId: 'stage-5',
      title: 'Local CV and LinkedIn localisation',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'CV localised',
      learnBody: 'Note CV and LinkedIn changes, then upload your updated CV.',
    ),
    const JourneyTaskDef(
      id: 's5-license',
      stageId: 'stage-5',
      title: 'Check if you need licence conversion',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Map licence conversion or onboarding steps with dates when your role '
          'needs a UK licence or registration. If your role does not need '
          'conversion, confirm that clearly.',
      openingAsk:
          'Does your target role need a UK licence conversion, or not for your role?',
    ),
    const JourneyTaskDef(
      id: 's5-credit',
      stageId: 'stage-5',
      title: 'Credit score engine checklist',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Start one UK credit-building step you can do now: confirm electoral '
          'roll registration when eligible, ask a landlord about rental '
          'reporting, or open a suitable starter product after you have a UK '
          'bank account. Reply with what you did — or that you are waiting on '
          'address / bank first.',
      openingAsk:
          'Which credit-building step will you take first, or what are you '
          'waiting on before you can?',
    ),
    // Why: students learn work rules / search before payroll N/A loops.
    const JourneyTaskDef(
      id: 's5-students-work-rules',
      stageId: 'stage-5',
      pathwayScope: 'students',
      title: 'Student work hours and government rules',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Look up your current student work conditions on GOV.UK and your CAS. Write your term-time and holiday '
          'hour limits in your own words. Do not invent hours — verify the official rule for your course type.',
      openingAsk:
          'What term-time and holiday work hours does your CAS / GOV.UK page allow?',
    ),
    const JourneyTaskDef(
      id: 's5-students-land-job-search',
      stageId: 'stage-5',
      pathwayScope: 'students',
      title: 'Start job search as soon as you land',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Use your university careers service, localise your CV, and shortlist three roles you can apply for within the law. '
          'No in-app job board — you research and apply yourself.',
      openingAsk:
          'Which three roles will you apply for first, and have you booked careers?',
      collectFields: ['targetJob', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's5-students-network-compete',
      stageId: 'stage-5',
      pathwayScope: 'students',
      title: 'Competitions and networking for post-study retention',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Join one society, competition, or networking event this term. Note the date and what skill or contact you want from it. '
          'This is your action — we do not sell event tickets or partner intros in this build.',
      openingAsk:
          'Which society, competition, or networking event will you join, and when?',
    ),
    const JourneyTaskDef(
      id: 's5-students-sponsor-ready',
      stageId: 'stage-5',
      pathwayScope: 'students',
      title: 'Build a profile sponsors notice',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'List projects, leadership, and skills; update LinkedIn; pick three employer names to research on the official '
          'sponsor register. Do not invent offers. No paid company listings in this App Store build.',
      openingAsk:
          'What three sponsor-register employers will you research, and what is missing on your profile?',
      collectFields: ['targetJob', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's5-side-hustle',
      stageId: 'stage-5',
      title: 'Visa-legal contracting / side-hustle plan',
      kind: JourneyTaskKind.submitText,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Confirm whether your visa allows side income or contracting. If '
          'allowed, draft a one-page plan (work type, hours, how you will stay '
          'inside the rules). If not allowed, say so clearly and stop.',
      openingAsk:
          'Does your visa allow side income — and if yes, what is the one-page plan?',
    ),
    const JourneyTaskDef(
      id: 's5-citizen-self-employment',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Self-employment / contracting plan (citizen)',
      kind: JourneyTaskKind.submitText,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      learnBody:
          'Plan HMRC self-employment registration, record-keeping, and your '
          'next filing date. Reply with registration status or the next date '
          'you will act.',
      openingAsk:
          'Have you registered with HMRC for self-employment, or what is the next date?',
    ),
    const JourneyTaskDef(
      id: 's5-citizen-dual-tax',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Dual-country tax residency worksheet',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Capture a simple UK/abroad day-count worksheet so residency risk is '
          'visible. Check current GOV.UK / treaty guidance — do not invent '
          'thresholds. Put the worksheet in Draft.',
      openingAsk:
          'Have you started a day-count worksheet for UK vs abroad days?',
    ),
    const JourneyTaskDef(
      id: 's5-advisor-tax',
      stageId: 'stage-5',
      title: 'Advisor checkpoint: tax structuring',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
    // Why: read payslip first, then tax code and pension from it.
    const JourneyTaskDef(
      id: 's5-payslip',
      stageId: 'stage-5',
      title: 'Read your payslip deductions (when you have one)',
      kind: JourneyTaskKind.learn,
      learnBody:
          'When you have a UK payslip, go through each line and note what each '
          'deduction is for. Query anything you do not recognise with payroll. '
          'If you are not on UK payroll yet, confirm that.',
      openingAsk:
          'Do you have a UK payslip to review, or are you not on payroll yet?',
    ),
    const JourneyTaskDef(
      id: 's5-tax-code',
      stageId: 'stage-5',
      title: 'Workplace rights and tax code (when employed)',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'After you can see a payslip or offer, note your tax code and check '
          'workplace rights / hours. If you are not employed in the UK yet, '
          'confirm that and revisit when you start.',
      openingAsk:
          'Do you have a UK tax code on a payslip or offer yet, or not on payroll?',
    ),
    const JourneyTaskDef(
      id: 's5-pension',
      stageId: 'stage-5',
      title: 'Understand workplace pension (when employed)',
      kind: JourneyTaskKind.learn,
      learnBody:
          'When you have a UK employer, find out whether they enrol you '
          'automatically, what comes out of your pay, and what happens if you '
          'opt out. If you have no UK employer yet, confirm that. Check the '
          'current rule on GOV.UK.',
      openingAsk:
          'Has an employer told you about a workplace pension, or do you have '
          'no UK employer yet?',
    ),
    const JourneyTaskDef(
      id: 's5-self-assessment',
      stageId: 'stage-5',
      title: 'Check if you need Self Assessment',
      kind: JourneyTaskKind.learn,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Check whether you must register with HMRC and file a return, and what '
          'records to keep — or confirm Self Assessment is not required yet. '
          'Check the current rule on GOV.UK. If you are on a visa, confirm '
          'self-employment is allowed first.',
      openingAsk:
          'Do you earn outside payroll in a way that needs Self Assessment, or '
          'is it not required yet?',
    ),
  ];

  // —— Stages 6–7 education-only ——
  // Why: brief → worksheet → remittance edu immediately before compare
  // (teach-before-commit). Stage 4 remittance is scam-refusal only.
  static final _stage6Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's6-learn-family',
      stageId: 'stage-6',
      title: 'Cross-border family briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Track monthly support after UK bills, sponsor thresholds, and '
          'absence days for ILR. Check current rules on GOV.UK.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's6-citizen-learn-family',
      stageId: 'stage-6',
      pathwayScope: 'britishCitizen',
      title: 'Citizen cross-border family briefing',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Track monthly support after UK bills, sponsor income thresholds, '
          'and evidence of relationship and accommodation. Check current rules '
          'on GOV.UK.',
    ),
    const JourneyTaskDef(
      id: 's6-family-sponsor',
      stageId: 'stage-6',
      title: 'Check family sponsorship planning',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'If you plan to sponsor family, cover current salary and dependents '
          'against official thresholds. If you are not planning to sponsor now, '
          'confirm that — you can revisit later. Check the current rule on GOV.UK.',
      openingAsk:
          'Are you planning to sponsor family now, or not planning to sponsor yet?',
    ),
    const JourneyTaskDef(
      id: 's6-ilr-tracker',
      stageId: 'stage-6',
      title: 'ILR / citizenship absence log',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Settlement tracker started',
      excludedPathways: ['britishCitizen'],
      learnBody:
          'If you are aiming at ILR or citizenship, start logging trips outside '
          'the country. If you are not aiming at ILR yet, confirm that clearly.',
      openingAsk:
          'Are you tracking absences for ILR/citizenship, or not aiming at ILR yet?',
    ),
    const JourneyTaskDef(
      id: 's6-citizen-sponsor-family',
      stageId: 'stage-6',
      pathwayScope: 'britishCitizen',
      title: 'Check sponsoring family as a British citizen',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen sponsor plan started',
      learnBody:
          'If you plan to sponsor family, cover sponsor income and evidence. If '
          'you are not planning to sponsor now, confirm that. Check the current '
          'rule on GOV.UK.',
      openingAsk:
          'Are you planning to sponsor family now, or not planning yet?',
    ),
    const JourneyTaskDef(
      id: 's6-child-benefit',
      stageId: 'stage-6',
      title: 'Check Child Benefit eligibility',
      kind: JourneyTaskKind.learn,
      trackKey: 'arrival_track',
      trackId: 'family',
      learnBody:
          'Check whether your visa conditions and residence allow Child Benefit, and how to claim. Check the current rule on GOV.UK.',
      openingAsk:
          'Do you have children living with you in the UK?',
    ),
    const JourneyTaskDef(
      id: 's6-school-transition',
      stageId: 'stage-6',
      title: 'Plan school moves for your children',
      kind: JourneyTaskKind.learn,
      trackKey: 'arrival_track',
      trackId: 'family',
      learnBody:
          'Note application deadlines for your local council, how in-year transfers work, and which documents are needed.',
      openingAsk:
          'Which school year is each child in?',
    ),
    const JourneyTaskDef(
      id: 's6-remittance-edu',
      stageId: 'stage-6',
      title: 'Regulated remittance education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Use regulated providers, compare total fees, and keep receipts. '
          'Avoid informal cash swaps that can freeze bank accounts. Next step: '
          'compare at least two authorised providers for your corridor.',
      badgeOnVerify: 'Remittance aware',
    ),
    const JourneyTaskDef(
      id: 's6-remittance-comparison',
      stageId: 'stage-6',
      title: 'Compare regulated ways to send money home',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare providers on fee, exchange rate, speed and regulation for sending money to your home country, and check that each provider is authorised.',
      openingAsk:
          'Which two regulated providers will you compare for fee, rate, and speed?',
    ),
    const JourneyTaskDef(
      id: 's6-scam-investment',
      stageId: 'stage-6',
      title: 'Avoid investment scams at home and abroad',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check that an investment or property seller is regulated and real before you pay, and never rely on promises of guaranteed returns.',
      openingAsk:
          'Has anyone pitched you an investment with guaranteed returns?',
    ),
  ];

  // Why: host basics → draft plan (emergency fund first) → home invest / trade.
  static final _stage7Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's7-host-wealth',
      stageId: 'stage-7',
      title: 'Host-country wealth building education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Learn the difference between cash ISA, stocks and shares ISA, and '
          'workplace pension. Emergency fund first, then long-term wrappers. '
          'Verify any adviser is FCA-registered.',
      badgeOnVerify: 'Wealth basics',
    ),
    const JourneyTaskDef(
      id: 's7-wealth-plan',
      stageId: 'stage-7',
      title: 'Personal wealth education plan',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Wealth plan drafted',
      learnBody:
          'Write one short page: emergency fund target, next ISA/pension step, '
          'and risk comfort — before researching home-country investments.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-citizen-wealth-plan',
      stageId: 'stage-7',
      pathwayScope: 'britishCitizen',
      title: 'Returning-citizen wealth education plan',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen wealth plan drafted',
      learnBody:
          'Write one short page covering ISA, pension, and how home-country '
          'assets fit after an emergency fund.',
    ),
    const JourneyTaskDef(
      id: 's7-home-invest',
      stageId: 'stage-7',
      title: 'Safe home-country investing education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prefer regulated instruments over cash to a relative. If buying '
          'land or property, use escrow lawyers and titled documentation.',
    ),
    const JourneyTaskDef(
      id: 's7-trade',
      stageId: 'stage-7',
      title: 'Import / export awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Cover three lanes — all education-only, no marketplace. '
          '(1) Commercial trade: map HS codes, partner with licensed freight '
          'forwarders, keep invoices, and check leave conditions before '
          'starting. '
          '(2) Sending things home: clothes, closed medicines, foods, and '
          'similar care parcels — declare contents honestly, prefer licensed '
          'carriers, and verify what home-country customs allow before you '
          'post. '
          '(3) Bringing things from home: clothes, food, meds, and similar — '
          'check host-country customs on restricted foods and medicines, keep '
          'prescriptions with meds, and do not invent duty amounts or ban '
          'lists; verify on official customs pages.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-citizen-trade',
      stageId: 'stage-7',
      pathwayScope: 'britishCitizen',
      title: 'Citizen import / export awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Cover three lanes — all education-only, no marketplace. '
          '(1) Commercial trade: map HS codes, partner with licensed freight '
          'forwarders, keep invoices, and prefer regulated corridors when '
          'moving goods between Nigeria and the UK. '
          '(2) Sending things home: clothes, closed medicines, foods, and '
          'similar care parcels — declare contents honestly, prefer licensed '
          'carriers, and verify what destination customs allow before you '
          'post. '
          '(3) Bringing things from home: clothes, food, meds, and similar — '
          'check UK / host customs on restricted foods and medicines, keep '
          'prescriptions with meds, and do not invent duty amounts or ban '
          'lists; verify on official customs pages.',
    ),
  ];

  /// Destination-Nigeria end-to-end pack (UK→NG and other → NG).
  ///
  /// Why: GB keeps the deep UKVI catalog; NG members need a parallel spine from
  /// first steps through settlement and thriving — still information-only,
  /// never invent fees/thresholds, always point at official sources.
  static final _ngDestinationFoundation = <JourneyTaskDef>[
    // —— Stage 1: first steps ——
    const JourneyTaskDef(
      id: 's1-ng-dest-overview',
      stageId: 'stage-1',
      destinationScope: 'NG',
      title: 'Relocating to Nigeria — first steps',
      openingWelcome:
          'Welcome to your Nigeria relocation Journey. We’ll cover documents, '
          'entry prep, first 90 days, work, family, and careful wealth — always '
          'check current rules on official Nigerian government sites.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm your intended entry category (study, work, visit, family, '
          'or citizen return). Note what is still unclear. Do not invent fees — '
          'verify current requirements on official sources.',
      openingAsk:
          'Which entry category fits you best right now, and how firm is your timeline?',
      collectFields: ['timelineNote', 'openToOtherDestinations'],
      badgeOnVerify: 'Nigeria journey started',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-docs-scams',
      stageId: 'stage-1',
      destinationScope: 'NG',
      title: 'Documents and scam awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'List the core identity and supporting documents you already have. '
          'Never pay an unlicensed intermediary for “guaranteed” entry. Prefer '
          'official portals and keep receipts.',
      openingAsk:
          'Which core documents do you already have, and who are you trusting for advice?',
      badgeOnVerify: 'Docs & scam check',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-data-protection',
      stageId: 'stage-1',
      destinationScope: 'NG',
      title: 'Protect your data and identity',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Share identity documents only through channels you trust. Prefer '
          'official portals over informal collectors. Keep a private inventory '
          'of what you have shared and with whom.',
      openingAsk:
          'Where have you already shared passport or ID scans — and with whom?',
      badgeOnVerify: 'Data care brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's1-uk-exit-awareness',
      stageId: 'stage-1',
      destinationScope: 'NG',
      corridorScope: 'uk',
      title: 'Leaving the UK — exit admin awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Sketch what you must close or pause in the UK before departure '
          '(tenancy, council tax, GP, banks, workplace). Tax residency questions '
          'are education-only — verify current HMRC / official guidance; this is '
          'not personalised tax advice.',
      openingAsk:
          'What UK admin still needs a close-down date — home, tax, bank, or GP?',
      badgeOnVerify: 'UK exit sketch',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's1-ng-citizen-return',
      stageId: 'stage-1',
      destinationScope: 'NG',
      pathwayScope: 'nigerianCitizen',
      title: 'Returning as a Nigerian citizen',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm passport validity, any dual-nationality travel plans, and '
          'where you will stay in the first weeks. Verify current entry '
          'formalities for citizens on official sources.',
      openingAsk:
          'Is your Nigerian passport ready for travel, and where will you stay first?',
      badgeOnVerify: 'Citizen return brief',
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-students-school',
      stageId: 'stage-1',
      destinationScope: 'NG',
      pathwayScope: 'students',
      title: 'School or course shortlist in Nigeria',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Shortlist schools or courses and note application or enrolment '
          'windows from official institution pages. Capture what is confirmed '
          'vs still exploring in Draft. Do not invent fees.',
      openingAsk:
          'Which schools or courses are on your shortlist, and what is confirmed?',
      collectFields: ['timelineNote', 'highestQualification', 'otherNote'],
      badgeOnVerify: 'NG study shortlist',
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-workers-offer',
      stageId: 'stage-1',
      destinationScope: 'NG',
      pathwayScope: 'workers',
      title: 'Work offer and role clarity in Nigeria',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Clarify employer, role, and whether a written offer exists. Prefer '
          'verifiable employers. Never pay upfront for a guaranteed job. Capture '
          'what is still missing in Draft.',
      openingAsk:
          'Do you have a written role or offer yet — and what still needs clarifying?',
      collectFields: ['salaryAmount', 'highestQualification', 'otherNote'],
      badgeOnVerify: 'NG role clarity',
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-family-purpose',
      stageId: 'stage-1',
      destinationScope: 'NG',
      pathwayScope: 'family',
      title: 'Family relocation purpose and household plan',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Name who is relocating in the first wave and who joins later. Note '
          'school-age children and any dependent care needs. Capture the plan '
          'in Draft without inventing permit rules.',
      openingAsk:
          'Who moves in the first wave, and what family timing still needs a decision?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'NG family purpose',
    ),
    const JourneyTaskDef(
      id: 's1-ng-dest-visitors-ties',
      stageId: 'stage-1',
      destinationScope: 'NG',
      pathwayScope: 'visitors',
      title: 'Visit purpose and return ties',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Write a simple visit purpose, intended length, and where you will stay. '
          'Keep return ties honest. Prefer official entry guidance over agents '
          'who promise extensions.',
      openingAsk:
          'What is the visit purpose, and when do you intend to leave Nigeria?',
      badgeOnVerify: 'NG visit brief',
    ),

    // —— Stage 2: funding & credentials ——
    const JourneyTaskDef(
      id: 's2-ng-dest-funding',
      stageId: 'stage-2',
      destinationScope: 'NG',
      title: 'Funding and credentials for Nigeria',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Sketch a simple funding plan (savings, salary, family support) and '
          'note any certificates that may need attestation or translation. '
          'Verify current rules — do not rely on remembered fee amounts.',
      openingAsk:
          'How will you fund the first three months, and which credentials matter most?',
      collectFields: ['fundingSource', 'highestQualification'],
      badgeOnVerify: 'Funding sketch',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's2-ng-dest-fx-runway',
      stageId: 'stage-2',
      destinationScope: 'NG',
      title: 'FX and first-90 cash runway',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Build a first-90-days cash sketch including an FX buffer. Prefer '
          'regulated transfer channels. Capture the plan in Draft — no invented '
          'rates or guaranteed spreads.',
      openingAsk:
          'How many months of cash runway do you want on arrival, and what FX buffer feels safe?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
      badgeOnVerify: 'FX runway sketch',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's2-ng-dest-credentials-attest',
      stageId: 'stage-2',
      destinationScope: 'NG',
      title: 'Credential attestation and recognition',
      kind: JourneyTaskKind.learn,
      learnBody:
          'List certificates that may need attestation, notarisation, or local '
          'recognition. Prefer official attestation channels. Do not invent '
          'processing times — verify on the current official page.',
      openingAsk:
          'Which certificates might need attestation before you start work or school?',
      badgeOnVerify: 'Attestation list',
      excludedPathways: ['britishCitizen', 'nigerianCitizen'],
    ),
    const JourneyTaskDef(
      id: 's2-ng-dest-insurance',
      stageId: 'stage-2',
      destinationScope: 'NG',
      title: 'Travel and health cover sketch',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Sketch travel and early health cover options. Prefer regulated '
          'insurers and read exclusions. This is education — not a product sale.',
      openingAsk:
          'Do you already have travel or health cover that will work in Nigeria?',
      badgeOnVerify: 'Cover sketch',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's2-uk-shipping-exit',
      stageId: 'stage-2',
      destinationScope: 'NG',
      corridorScope: 'uk',
      title: 'Shipping and household exit from the UK',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Decide what to ship vs sell vs buy locally. Prefer licensed movers and '
          'keep an inventory. Verify customs guidance on official sources — do '
          'not invent duty amounts.',
      openingAsk:
          'What will you ship from the UK, and what will you buy after arrival?',
      badgeOnVerify: 'UK shipping plan',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's2-ng-citizen-logistics',
      stageId: 'stage-2',
      destinationScope: 'NG',
      pathwayScope: 'nigerianCitizen',
      title: 'Returnee logistics and shipping',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Decide what to ship vs buy locally, and sketch temporary housing. '
          'If moving with family, note school calendars. Prefer licensed movers.',
      openingAsk:
          'What will you ship, and where will you stay for the first month?',
      badgeOnVerify: 'Returnee logistics',
    ),
    const JourneyTaskDef(
      id: 's2-ng-dest-students-fees',
      stageId: 'stage-2',
      destinationScope: 'NG',
      pathwayScope: 'students',
      title: 'School fees and study funding plan',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Capture fee deadlines and funding sources from official school pages '
          'in Draft. Do not invent amounts — verify current figures yourself.',
      openingAsk:
          'What fee deadlines do you know, and how will you fund them?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
      badgeOnVerify: 'Study funding plan',
    ),
    const JourneyTaskDef(
      id: 's2-ng-dest-workers-contract',
      stageId: 'stage-2',
      destinationScope: 'NG',
      pathwayScope: 'workers',
      title: 'Contract and onboarding money check',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Note start date, pay frequency, and any relocation support in writing. '
          'Capture gaps in Draft. Prefer written terms over verbal promises.',
      openingAsk:
          'What is written about start date, pay, and relocation support — and what is missing?',
      collectFields: ['salaryAmount', 'fundingSource', 'timelineNote'],
      badgeOnVerify: 'Contract money check',
    ),

    // —— Stage 3: entry, travel, arrive ——
    const JourneyTaskDef(
      id: 's3-ng-dest-entry-prep',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Entry / permit preparation',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm the official channel for your entry category and gather the '
          'checklist from that source. Book appointments only through published '
          'channels. This is information about published process — not '
          'personalised immigration advice.',
      openingAsk:
          'Have you opened the official checklist for your entry category yet?',
      badgeOnVerify: 'Entry prep',
      excludedPathways: ['britishCitizen', 'nigerianCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-official-channels',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Official channels and appointment hygiene',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Bookmark the official portals for your entry category. Refuse '
          'middlemen who ask for cash to “speed” a government process. Keep '
          'receipts for every official payment.',
      openingAsk:
          'Which official portal are you using, and has anyone offered a paid shortcut?',
      badgeOnVerify: 'Official channels',
      excludedPathways: ['britishCitizen', 'nigerianCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-citizen-travel',
      stageId: 'stage-3',
      destinationScope: 'NG',
      pathwayScope: 'nigerianCitizen',
      title: 'Citizen travel and arrival plan',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm travel dates, who meets you, and first-night housing. Keep '
          'digital and paper copies of identity documents separately.',
      openingAsk:
          'What is your intended arrival city, and who meets you at the airport?',
      badgeOnVerify: 'Citizen travel plan',
    ),
    // Why: scam check before housing/flights commit.
    const JourneyTaskDef(
      id: 's3-ng-dest-scam-agents',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Agent and document scam check before travel',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Refuse cash-only airport fixers and unverified document sellers. Prefer '
          'official channels. If something feels rushed or secret, pause and verify.',
      openingAsk:
          'Has anyone offered a paid airport or document shortcut this week?',
      badgeOnVerify: 'Pre-travel scam check',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-pack-docs',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Travel-day document pack',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Pack passport, entry approvals, address proof for first nights, and '
          'emergency contacts in both digital and paper form — stored separately. '
          'Do not invent a border Q&A script; use official guidance.',
      openingAsk:
          'Which documents are packed as paper and which as offline digital copies?',
      badgeOnVerify: 'Doc pack ready',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-temp-housing',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'First-night and temporary housing',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Lock a first-night plan (family, hotel, or verified short stay). Never '
          'pay large deposits to strangers before a verified booking. Capture the '
          'address and contact in Draft.',
      openingAsk:
          'Where will you sleep the first night — and is that booking or invite confirmed?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'First-night plan',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-landing-cash',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Landing cash and FX contingency',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Sketch landing cash for transport, SIM, food, and a few nights of '
          'housing buffer. Prefer regulated FX. Capture the plan in Draft — no '
          'invented rates.',
      openingAsk:
          'How much landing cash and FX contingency have you set aside for the first days?',
      collectFields: ['fundingSource', 'otherNote'],
      badgeOnVerify: 'Landing cash plan',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-flights-book',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Book flights to Nigeria',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Book only when first-night housing and entry readiness are clear. '
          'Instruct book + stuck-help invite; reply with arrival date and '
          'airport; calendar with default ~2-day remind + ask preferred remind '
          'time. If already booked/done, acknowledge — do not re-ask. Prefer '
          'reputable airlines / agents. Capture itinerary in Draft.',
      openingAsk:
          'Have you booked — and what are the arrival date and airport? (Reply here if stuck.)',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'Flights booked',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-students-enrol',
      stageId: 'stage-3',
      destinationScope: 'NG',
      pathwayScope: 'students',
      title: 'Enrolment and school start dates',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Confirm enrolment or registration steps from the school’s official '
          'pages. Capture start dates in Draft. Do not invent fee deadlines.',
      openingAsk:
          'What enrolment step is next, and what start date is confirmed?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'Enrolment dates',
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-workers-start',
      stageId: 'stage-3',
      destinationScope: 'NG',
      pathwayScope: 'workers',
      title: 'Job start and workplace onboarding dates',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Confirm written start date and any onboarding location. Capture gaps '
          'in Draft. Prefer employer HR channels over informal recruiters.',
      openingAsk:
          'What start date is written, and where do you report on day one?',
      collectFields: ['timelineNote', 'salaryAmount', 'otherNote'],
      badgeOnVerify: 'Start date locked',
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-confirm-arrived',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Confirm arrived in Nigeria',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Confirm you have landed and reached your first housing or trusted '
          'host. Capture arrival city and date in Draft. Completing this step '
          'supports Stage 4 unlock — same pattern as the UK arrival confirm.',
      openingAsk:
          'Have you landed and reached your first housing or host — ready to mark arrived?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'Arrived in Nigeria',
      excludedPathways: ['britishCitizen'],
    ),

    // —— Stage 4: first 90 days ——
    const JourneyTaskDef(
      id: 's4-ng-dest-first-90',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'First 90 days in Nigeria',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prioritise a local SIM, bank account options, housing contract '
          'checks, and reliable power/internet. Learn neighbourhood safety '
          'basics from trusted local contacts — not social-media rumours.',
      openingAsk:
          'What is your top priority in the first two weeks — banking, housing, or connectivity?',
      badgeOnVerify: 'First 90 plan',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-arrival-track',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Choose arrival track: solo vs family',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'arrival_track',
      setsTrackValue: 'solo',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-sim-power',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Local SIM, data, and power/internet',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Get a local SIM with ID as required by the operator. Sketch backup '
          'power and internet for work-from-home days. Capture progress in Draft.',
      openingAsk:
          'Do you have a local number yet, and what is your power/internet backup?',
      collectFields: ['otherNote'],
      badgeOnVerify: 'SIM & power',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-nin-identity',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'NIN and local identity admin',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Check NIN status on official portals and note any update appointments. '
          'Prefer official channels. Capture what is done vs pending in Draft.',
      openingAsk:
          'Is your NIN ready, or what update step is next?',
      collectFields: ['otherNote'],
      badgeOnVerify: 'NIN admin',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-banking-housing',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Banking and housing basics',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare bank account requirements on official bank pages. For '
          'housing basics: keep a written agreement when you can, keep '
          'receipts, and verify agent claims independently — this is settlement '
          'education, not the UK Stage 3 written-terms AI ACT.',
      openingAsk:
          'Will you open a local account first, or confirm written housing '
          'basics first?',
      badgeOnVerify: 'Banking & housing brief',
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-tax-tin',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Tax ID / TIN awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Learn how tax registration works for your situation on official tax '
          'authority pages. This is education — not personalised tax advice. '
          'Do not invent rates or thresholds.',
      openingAsk:
          'Do you already have a local tax ID, or is registration still ahead?',
      badgeOnVerify: 'TIN awareness',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-healthcare',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Healthcare and emergency contacts',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Identify a nearby clinic or hospital and an emergency contact. Note '
          'any insurance cards. Capture the plan in Draft.',
      openingAsk:
          'Where will you go for urgent care, and who is your local emergency contact?',
      collectFields: ['otherNote'],
      badgeOnVerify: 'Healthcare plan',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-tenancy-rights',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Tenancy rights and written agreements',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prefer written agreements, receipts, and clear notice terms. Avoid '
          'large cash deposits without documentation. Verify agent claims.',
      openingAsk:
          'Is your housing agreement written — and what deposit proof do you have?',
      badgeOnVerify: 'Tenancy check',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-utilities',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Utilities and everyday admin',
      kind: JourneyTaskKind.learn,
      learnBody:
          'List utilities you must set up or take over. Prefer receipts and '
          'named accounts. Refuse unexplained cash-only utility middlemen.',
      openingAsk:
          'Which utilities are active on your name — and which still need setup?',
      badgeOnVerify: 'Utilities brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-driving',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Driving and local mobility',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check current rules for using a foreign licence and any conversion '
          'steps on official pages. Prefer reputable transport for night travel.',
      openingAsk:
          'Will you drive, use ride-hail, or both — and what licence step is next?',
      badgeOnVerify: 'Mobility brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-scam-housing-job',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Housing and job scam checklist',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Never pay before a verified viewing or written employer onboarding. '
          'Cross-check listings and offers with trusted contacts. Pause if rushed.',
      openingAsk:
          'Have you been asked to pay before a viewing or job start — and what did you do?',
      badgeOnVerify: 'Scam checklist',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-ng-citizen-admin',
      stageId: 'stage-4',
      destinationScope: 'NG',
      pathwayScope: 'nigerianCitizen',
      title: 'Returnee local admin',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check whether your NIN and other registrations need updating. Prefer '
          'official portals. Keep a checklist of appointments for the first month.',
      openingAsk:
          'Which local registrations do you already know need updating?',
      badgeOnVerify: 'Returnee admin',
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-students-campus',
      stageId: 'stage-4',
      destinationScope: 'NG',
      pathwayScope: 'students',
      title: 'Campus or school first-week settle',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Confirm campus ID, housing near school, and orientation dates from '
          'official school channels. Capture status in Draft. Watch housing scams.',
      openingAsk:
          'What campus settle steps are done, and what still blocks week one?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'Campus settle',
    ),

    // —— Stage 5: career & income ——
    const JourneyTaskDef(
      id: 's5-ng-dest-career-edu',
      stageId: 'stage-5',
      destinationScope: 'NG',
      title: 'Work and income basics in Nigeria',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Sketch how you will earn in the first months (salary, freelancing, '
          'business). Prefer written offers and official tax registration pages. '
          'Never pay upfront for a “guaranteed” job. Verify current rules on '
          'official sources — this is education, not personalised tax advice.',
      openingAsk:
          'How do you expect to earn in the first three months, and what still needs checking?',
      badgeOnVerify: 'NG career brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's5-ng-dest-cv-localise',
      stageId: 'stage-5',
      destinationScope: 'NG',
      title: 'Localise CV and professional profile',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Adapt your CV and LinkedIn (or local equivalent) for Nigerian '
          'recruiters: clear phone, city, and role targeting. Capture changes '
          'in Draft. No in-app job board in this build.',
      openingAsk:
          'What did you change on your CV or profile for the Nigerian market?',
      collectFields: ['highestQualification', 'otherNote'],
      badgeOnVerify: 'CV localised',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's5-ng-dest-tax-paye',
      stageId: 'stage-5',
      destinationScope: 'NG',
      title: 'Payroll and tax basics education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Learn how PAYE or self-employed registration is described on official '
          'tax pages for your situation. Education only — verify current rules; '
          'no personalised tax structuring.',
      openingAsk:
          'Are you on payroll, freelancing, or both — and what tax step is next?',
      badgeOnVerify: 'Tax basics',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's5-ng-dest-side-income',
      stageId: 'stage-5',
      destinationScope: 'NG',
      title: 'Side income and scam-safe hustles',
      kind: JourneyTaskKind.learn,
      learnBody:
          'If you add side income, prefer written clients and regulated payment '
          'rails. Refuse upfront fees for “placement”. Keep a simple income log.',
      openingAsk:
          'Are you planning side income — and what scam check will you run first?',
      badgeOnVerify: 'Side income brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's5-ng-citizen-dual-tax',
      stageId: 'stage-5',
      destinationScope: 'NG',
      pathwayScope: 'nigerianCitizen',
      title: 'Cross-border tax awareness for returnees',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Note which tax years and countries may still need filings. Prefer '
          'official HMRC and Nigerian tax authority pages. Education only — not '
          'personalised dual-tax advice.',
      openingAsk:
          'Which tax years or countries still feel unresolved after your return?',
      badgeOnVerify: 'Dual-tax awareness',
    ),
    const JourneyTaskDef(
      id: 's5-ng-dest-students-work',
      stageId: 'stage-5',
      destinationScope: 'NG',
      pathwayScope: 'students',
      title: 'Study-to-work transition education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check official school career pages and any published work rules for '
          'your programme. Prefer campus career services over strangers offering '
          'placements for a fee.',
      openingAsk:
          'What study-to-work step is next according to your school’s official guidance?',
      badgeOnVerify: 'Study-work brief',
    ),

    // —— Stage 6: family (education only) ——
    const JourneyTaskDef(
      id: 's6-ng-dest-family-edu',
      stageId: 'stage-6',
      destinationScope: 'NG',
      title: 'Family and school planning in Nigeria',
      kind: JourneyTaskKind.learn,
      learnBody:
          'If moving with family, note school term timing and documents schools '
          'usually ask for. Prefer official school/board pages. Remittance and '
          'family support products are education-only here — no money-transfer marketplace.',
      openingAsk:
          'Are you relocating solo or with family, and what school timing matters?',
      badgeOnVerify: 'NG family brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's6-ng-dest-school-transition',
      stageId: 'stage-6',
      destinationScope: 'NG',
      title: 'School transition checklist',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'List documents schools commonly request (transcripts, IDs, health '
          'records) and what you still need. Capture the checklist in Draft. '
          'Verify each school’s official list.',
      openingAsk:
          'Which school documents do you already have, and which are still missing?',
      collectFields: ['timelineNote', 'otherNote'],
      badgeOnVerify: 'School docs list',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's6-ng-dest-remittance-edu',
      stageId: 'stage-6',
      destinationScope: 'NG',
      title: 'Family support and remittance education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare regulated remittance options for family support. Education '
          'only — no money-transfer marketplace in this build. Refuse cash-only '
          'middlemen who will not show receipts.',
      openingAsk:
          'How will family money move — and which regulated channel are you considering?',
      badgeOnVerify: 'Remittance education',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's6-ng-dest-scam-family',
      stageId: 'stage-6',
      destinationScope: 'NG',
      title: 'Family investment and land scam awareness',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Treat unsolicited land and investment pitches as scams until proven '
          'with independent verification. Prefer licensed professionals and '
          'written title checks. No invest marketplace here.',
      openingAsk:
          'Has anyone pitched land or family investments since you planned the move?',
      badgeOnVerify: 'Family scam brief',
      excludedPathways: ['britishCitizen'],
    ),

    // —— Stage 7: wealth (education only) ——
    const JourneyTaskDef(
      id: 's7-ng-dest-wealth-edu',
      stageId: 'stage-7',
      destinationScope: 'NG',
      title: 'Careful wealth and scam awareness in Nigeria',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Build a simple personal wealth education plan: emergency buffer first, '
          'then regulated products. Treat unsolicited investment WhatsApp pitches '
          'as scams until proven otherwise. No invest/trade marketplace in this build.',
      openingAsk:
          'What is your first money priority after settling — buffer, housing, or school fees?',
      badgeOnVerify: 'NG wealth brief',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-ng-dest-emergency-buffer',
      stageId: 'stage-7',
      destinationScope: 'NG',
      title: 'Emergency buffer before investing',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Set a personal emergency-buffer target in months of essential costs. '
          'Capture the target and current gap in Draft. Education only.',
      openingAsk:
          'How many months of essential costs do you want as a buffer, and where are you today?',
      collectFields: ['fundingSource', 'otherNote'],
      badgeOnVerify: 'Buffer target',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-ng-dest-regulated-products',
      stageId: 'stage-7',
      destinationScope: 'NG',
      title: 'Regulated products education',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prefer products from regulated providers. Learn how to check '
          'regulatory status on official pages. No product recommendations or '
          'marketplace in this build.',
      openingAsk:
          'Which regulated provider category are you researching first — bank, pension, or other?',
      badgeOnVerify: 'Regulated products',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-ng-dest-scam-wealth',
      stageId: 'stage-7',
      destinationScope: 'NG',
      title: 'Wealth scam refusal practice',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Write a simple refusal line for unsolicited investment pitches. Pause '
          'any deal that demands secrecy or same-day cash. Education only.',
      openingAsk:
          'What refusal line will you use when someone pitches a guaranteed return?',
      badgeOnVerify: 'Wealth scam practice',
      excludedPathways: ['britishCitizen'],
    ),
  ];
}
