import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Static Journey curriculum: all pathways × stages 1–7 (stubs for scaffold).
///
/// Copy contract (one job per surface — say each point once):
/// - [JourneyStageDef.summary]: stage overview on Journey list only
/// - [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody]: companion
///   opening scope + RAG fuel only — **never** task-sheet page chrome
/// - [JourneyTaskDef.openingAsk]: preferred local reply-trigger (process
///   question/request); kind fallbacks when null — never sheet CTA copy
/// - Opening chat structure: welcome → scope → reply trigger
///   (`buildJourneyOpeningBeats`); sheet shows Progress above companion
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
      whyItMatters:
          'We take it step by step with you: you move stage by stage, and each '
          'answer builds a clearer plan for you.',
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
    // Workers
    const JourneyTaskDef(
      id: 's1-workers-credential-audit',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Check your qualifications and salary',
      whyItMatters:
          'Your study history, job, and pay decide which routes are realistic '
          'and what exams or sponsorship you still need.',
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
      whyItMatters:
          'Course choice, funding, and career aim decide whether study is worth '
          'the cost and which visas follow.',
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
      whyItMatters:
          'High-demand careers and research paths fund and visa differently.',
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
      whyItMatters:
          'A clear, safe account of your situation helps you know when free '
          'legal advice is needed.',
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
      whyItMatters:
          'In-country, resettlement, and humanitarian routes need different evidence.',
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
      whyItMatters:
          'Sponsor income and relationship evidence must be in place before you apply.',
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
      whyItMatters:
          'Spouses, children, and adult relatives need different documents.',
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
      whyItMatters:
          'The right endorsing body must fit your business before you build a full plan.',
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
      whyItMatters:
          'Exceptional Talent and Innovator Founder settle on different timelines.',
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
      whyItMatters:
          'Birth certificates or ballot results must be clear before you pay fees.',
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
      whyItMatters:
          'A two-year Youth Mobility plan differs from Ancestry that can lead to settlement.',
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
      whyItMatters:
          'If you hold dual nationality, you must travel on a valid British '
          'passport (or have a Certificate of Entitlement).',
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
      whyItMatters:
          'Without a visa to file, focus on housing, taxes, shipping, and finances.',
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
      whyItMatters:
          'Documents, housing, shipping, and flights need a clear order before you leave.',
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
      whyItMatters:
          'If you have lived in the UK before, you may still have an NI number, '
          'bank account, or GP to reactivate.',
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
      whyItMatters:
          'Your temporary role and sponsor certificate must meet the religious worker rules.',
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
      whyItMatters:
          'A clear trip purpose and strong proof you will return home are central to a visit.',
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
      whyItMatters:
          'Holiday, business, and medical visits need different proof.',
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
      whyItMatters:
          'If your route is unclear, a few answers will point you toward the right pathway.',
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
      whyItMatters:
          'Some postgraduate courses in sensitive subjects need clearance before you apply, and missing it can lead to a refusal.',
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
      whyItMatters:
          'Some roles, such as health, education and security, need a criminal record check before you can start.',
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
      whyItMatters:
          'Only licensed sponsors can support a student visa, and your offers decide what you can do next.',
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
      whyItMatters:
          'A clear record of projects, leadership and skills helps UK employers see you as a sponsorship-ready candidate.',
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
      whyItMatters:
          'Name or date-of-birth mismatches between your NIN record and your passport can block applications and travel.',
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
      whyItMatters:
          'Slow school and exam-board verification is a common reason applications stall.',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen', 'visitors', 'asylum'],
      learnBody:
          'Gather your exam-board certificates, degree certificate and transcripts. Ask each issuer early how verification works and how long it takes, and keep certified copies.',
      openingAsk:
          'Which certificates do you already have, and which still need requesting?',
    ),
    const JourneyTaskDef(
      id: 's1-scam-visa-fraud',
      stageId: 'stage-1',
      title: 'Spot visa and document fraud',
      whyItMatters:
          'Fake documents, bought visas and guaranteed offer letters can end your application and risk a ban.',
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
      whyItMatters:
          'Passport, phone and ID numbers shared in public can be used for fraud.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Never post passport, phone, national ID or bank details in the community. Share documents only through your Journey vault or with official bodies, and report anyone who asks for them.',
      openingAsk:
          'Do you know which details you should never post in chat?',
    ),
    // Why: thin pathway packs stay honest — shared spine + Chat for gaps.
    const JourneyTaskDef(
      id: 's1-chat-assisted-pathway',
      stageId: 'stage-1',
      title: 'How Chat helps on this pathway',
      whyItMatters:
          'This pathway uses the shared Journey spine; Chat fills route-specific gaps.',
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
      whyItMatters:
          'Sort money and proofs before you pay for exams or agencies.',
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
      whyItMatters:
          'Your savings timeline shows whether you can pay your own way soon, '
          'or need a longer savings and sponsorship plan.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'funding_track',
      setsTrackValue: 'self_funded',
      openingAsk: 'Which funding option fits you best right now?',
    ),
    const JourneyTaskDef(
      id: 's2-funding-self',
      stageId: 'stage-2',
      title: 'Self-funded next steps checklist',
      whyItMatters:
          'If your savings cover most of the costs, focus next on exams, offers, '
          'and any agency or sponsor steps your pathway needs.',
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
      whyItMatters:
          'If monthly savings are low, plan small regular savings, grants, and '
          'fair recruiter help.',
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
      whyItMatters:
          'English test scores and professional registration can expire — plan '
          'them early.',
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
      whyItMatters:
          'Student money evidence must match the current living-cost rules, '
          'including the 28-day funds rule.',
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
      whyItMatters:
          'A clear timeline strengthens screening and legal referrals.',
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
      whyItMatters:
          'Keep proof that your sponsor can support the family in one place.',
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
      whyItMatters:
          'Endorsement packs need a clear story and supporting letters.',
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
      whyItMatters:
          'Citizens still need a clear plan for tax residency days, National '
          'Insurance, and the first months of rent.',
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
      whyItMatters:
          'Sea freight, air freight, and what you leave behind change cost and '
          'stress in your first week.',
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
      whyItMatters:
          'Dual nationals often start UK credit from zero — plan how you will '
          'build a record and which bank you will open first.',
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
      whyItMatters:
          'Entry clearance needs enough funds and, where required, a sponsor '
          'certificate.',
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
      whyItMatters:
          'Temporary religious roles still need a clear living-cost plan.',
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
      whyItMatters:
          'Large unexplained deposits often cause visitor refusals.',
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
      whyItMatters:
          'Write down what you can fund and which documents you already hold.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover funding and documents you already hold.',
      openingAsk:
          'What can you fund yourself, and which documents do you already hold?',
    ),
    const JourneyTaskDef(
      id: 's2-translations',
      stageId: 'stage-2',
      title: 'Get certified translations',
      whyItMatters:
          'Documents that are not in English usually need a certified translation to be accepted.',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'List documents that are not in English, such as certificates, bank statements and civil records. Check the current rule on GOV.UK. Use a translator who can certify their work.',
      openingAsk:
          'Which of your documents are not in English?',
    ),
    const JourneyTaskDef(
      id: 's2-workers-salary-threshold',
      stageId: 'stage-2',
      pathwayScope: 'workers',
      title: 'Check the salary rules for your role',
      whyItMatters:
          'The pay for your job must meet the route rules, and those rules change.',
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
      whyItMatters:
          'Funds must be held for a set period before you apply, and the evidence format matters.',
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
      whyItMatters:
          'Funding you do not have to repay lowers your budget risk.',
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
      whyItMatters: 'Mistakes at this stage waste non-refundable fees.',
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
      whyItMatters:
          'Focus on British travel docs, shipping, flights, and first-90-days cash.',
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
      whyItMatters:
          'CoS details must match your visa file before you submit.',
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
      whyItMatters:
          'Credibility interviews test consistency with your CAS and funds.',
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
      whyItMatters: 'Know your rights pack before screening.',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Prepare rights and screening watch-fors, then instruct them to reply '
          'with the interview date when they have it so it can go on the calendar.',
      openingAsk:
          'Do you already have a screening or interview date, or shall we prep what to expect first?',
    ),
    const JourneyTaskDef(
      id: 's3-family-ihs',
      stageId: 'stage-3',
      pathwayScope: 'family',
      title: 'IHS and biometrics submission pack',
      whyItMatters:
          'Health surcharge and biometrics must match the application.',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'Prepare IHS and biometrics watch-fors, instruct them to complete the '
          'official flow and reply with the biometrics date, then upload the pack.',
      openingAsk:
          'Have you paid IHS yet, and do you have a biometrics appointment date?',
    ),
    const JourneyTaskDef(
      id: 's3-innovator-file',
      stageId: 'stage-3',
      pathwayScope: 'innovator',
      title: 'Endorsement application and visa filing',
      whyItMatters: 'Endorsement and visa steps must stay aligned.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Cover filing order, then upload your application pack.',
    ),
    const JourneyTaskDef(
      id: 's3-ancestry-entry',
      stageId: 'stage-3',
      pathwayScope: 'ancestryYms',
      title: 'Entry clearance and switching strategy',
      whyItMatters: 'Plan the next visa before the current leave expires.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover entry clearance and any switch plan.',
    ),
    const JourneyTaskDef(
      id: 's3-citizen-travel-pack',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Travel pack: British passport, shipping, and arrival cash',
      whyItMatters:
          'Board with the correct British travel document, ship belongings, '
          'and land with enough cash before banking is fully set up.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Cover passport, shipping, and cash, then upload your travel pack.',
    ),
    const JourneyTaskDef(
      id: 's3-citizen-advisor-logistics',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Advisor checkpoint: citizen logistics audit',
      whyItMatters:
          'Book a human review of passport, tax residency plan, and housing '
          'runway before non-refundable freight or long leases.',
      kind: JourneyTaskKind.advisorCheckpoint,
      badgeOnVerify: 'Citizen logistics advisor booked',
    ),
    const JourneyTaskDef(
      id: 's3-religious-entry',
      stageId: 'stage-3',
      pathwayScope: 'temporaryReligious',
      title: 'Entry clearance pack',
      whyItMatters: 'Temporary roles still need a clean clearance file.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'List clearance documents, then upload your pack.',
    ),
    const JourneyTaskDef(
      id: 's3-visitors-border',
      stageId: 'stage-3',
      pathwayScope: 'visitors',
      title: 'Biometrics and border officer Q&A prep',
      whyItMatters:
          'Practice answers that match your itinerary before you travel.',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Prepare border Q&A and biometrics watch-fors. If biometrics is required, '
          'instruct them to book officially and reply with the date; otherwise confirm '
          'not required and practise itinerary-matched answers.',
      openingAsk:
          'Is biometrics required for your visit, and have you practised your border answers?',
    ),
    const JourneyTaskDef(
      id: 's3-other-dossier',
      stageId: 'stage-3',
      pathwayScope: 'other',
      title: 'Application dossier stub',
      whyItMatters:
          'Keep every document you will show an officer in one vault.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'List what belongs in the dossier, then upload files.',
    ),
    const JourneyTaskDef(
      id: 's3-advisor-previsa',
      stageId: 'stage-3',
      title: 'Advisor checkpoint: pre-visa audit',
      whyItMatters:
          'Book a human review before you pay non-refundable visa fees.',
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
      whyItMatters:
          'Applicants from some countries need a TB test at an approved clinic before they apply.',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen', 'visitors'],
      badgeOnVerify: 'TB test booked',
      learnBody:
          'Prepare: check whether you need a TB test on the current GOV.UK rule, '
          'and note clinic list, lead time, and certificate validity. Then instruct '
          'them to book an approved clinic and reply with the appointment date and '
          'time (or say they are not required). Calendar the booking with a 2-day '
          'reminder; only then complete this step.',
      openingAsk:
          'Shall we check whether you need a TB test — then I will ask you to book and send me the date?',
    ),
    const JourneyTaskDef(
      id: 's3-ng-visa-appointment',
      stageId: 'stage-3',
      corridorScope: 'nigeria',
      title: 'Prepare for your visa biometrics appointment',
      whyItMatters:
          'A missed or badly prepared appointment delays the decision on your application.',
      kind: JourneyTaskKind.learn,
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Book your biometrics appointment at a UK visa application centre in Nigeria, confirm the booking, and bring what the centre lists. Use the official booking site only.',
      openingAsk:
          'Have you booked your appointment, and what do you still need to bring?',
    ),
    const JourneyTaskDef(
      id: 's3-scam-documents',
      stageId: 'stage-3',
      title: 'Check your agents and documents are genuine',
      whyItMatters:
          'Fake letters, paid shortcuts and agent scams cost applicants money and visas.',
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
      whyItMatters:
          'A complete digital pack in Workspace Documents is safer than '
          'scattered photos when you travel, apply, or prove identity.',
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
      whyItMatters:
          'Do not lock rent or pay housing deposits until biometrics / the '
          'interview is done and you know the decision.',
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
      whyItMatters:
          'Housing and flights only make sense after the uni’s pre-arrival '
          'checklist and real enrolment / orientation dates are clear.',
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
      whyItMatters:
          'Housing and flights only make sense after the job start date and '
          'any employer pre-arrival steps are clear.',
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
      whyItMatters:
          'Housing and flights only make sense after arrival timing and any '
          'school term dates for children are clear.',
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
      whyItMatters:
          'Housing and flights only make sense after settle start dates are clear.',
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
    const JourneyTaskDef(
      id: 's3-students-housing-search',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'Find halls or first student housing',
      whyItMatters:
          'Search after visa decision and school pre-travel dates — not while '
          'the interview outcome is still open.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      learnBody:
          'Only after visa decision and school pre-travel requirements: help '
          'them search for university halls, a known hostel, or a first private '
          'place that matches enrolment dates and budget. Prefer halls or '
          'verified hostels for the first nights when unsure. Never pay a '
          'deposit before a verified viewing or a written offer from a real '
          'landlord / agent — and never before a granted decision unless they '
          'explicitly accept that risk. Watch for advance-fee housing scams and '
          '“guaranteed rooms” from strangers. Shortlist options, note lead '
          'times, and only then move toward a written available-from date on '
          'the next step. No Meet & Greet or partner listings in this build.',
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
      whyItMatters:
          'Search after visa decision and employer pre-travel dates — not while '
          'the interview outcome is still open.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      learnBody:
          'Only after visa decision and employer pre-travel requirements: help '
          'them search for a hostel or first private place that matches the job '
          'start date, commute, and budget. Short temporary housing until first '
          'pay is fine when needed. Never pay a deposit before a verified '
          'viewing or a written offer from a real landlord / agent — and never '
          'before a granted decision unless they explicitly accept that risk. '
          'Watch for advance-fee housing scams and “guaranteed rooms” from '
          'strangers. Shortlist options, note lead times, and only then move '
          'toward a written available-from date on the next step. No Meet & '
          'Greet or partner listings in this build.',
      openingAsk:
          'Where are you looking for first housing near work — hostel or '
          'private — and what is still not confirmed?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-housing-search',
      stageId: 'stage-3',
      title: 'Find your first housing',
      whyItMatters:
          'Search after visa decision and pre-travel dates — not while the '
          'interview outcome is still open.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Housing search underway',
      excludedPathways: ['students', 'workers'],
      learnBody:
          'Only after visa decision and pre-travel requirements: help them '
          'search for a hostel or first private place that matches their start '
          'dates and budget. Never pay a deposit before a verified viewing or a '
          'written offer from a real landlord / agent — and never before a '
          'granted decision unless they explicitly accept that risk. Watch for '
          'advance-fee housing scams and “guaranteed rooms” from strangers. '
          'Shortlist options, note lead times, and only then move toward a '
          'written available-from date on the next step. No Meet & Greet or '
          'partner listings in this build.',
      openingAsk:
          'Where are you looking for first housing — hostel or private — and '
          'what is still not confirmed?',
      collectFields: ['fundingSource', 'timelineNote', 'otherNote'],
    ),
    // Why: advance-fee rental fraud usually hits while searching from overseas
    // (Action Fraud) — before FX/deposit lock and long before Stage 4 arrival.
    const JourneyTaskDef(
      id: 's3-scam-housing',
      stageId: 'stage-3',
      title: 'Safe housing search from abroad',
      whyItMatters:
          'Advance-fee rental scams target people who cannot view a UK property '
          'in person yet — paying first is how the money disappears.',
      kind: JourneyTaskKind.learn,
      badgeOnVerify: 'Housing scam checklist done',
      learnBody:
          'Before any holding deposit, rent, or “reservation” fee: never pay '
          'until you or a trusted person in the UK has verified the property '
          '(university, employer, friend/relative, or a confirmed viewing / '
          'verified video tour with a real agent). Prefer halls or known hostels '
          'for first nights when unsure. Refuse Western Union / money-transfer '
          'receipts, crypto, and urgent “send now or lose it” pressure. Ask for '
          'the tenancy agreement and safety certificates; check the agent is '
          'genuine (redress scheme / official site) before money moves. Point to '
          'Action Fraud / Shelter student renting-scam guidance and current '
          'GOV.UK deposit rules — never invent fee caps. This is logistics safety '
          '— not a housing marketplace or legal advice.',
      openingAsk:
          'Has anyone asked you to pay a deposit or reservation fee before a '
          'verified viewing — and who will check the property if you are abroad?',
    ),
    // Why: AI red-flags must run on the real draft/terms before FX/deposit and
    // move-in lock — Stage 4 is too late for overseas signers (id is s3-*).
    const JourneyTaskDef(
      id: 's3-housing-lease',
      stageId: 'stage-3',
      title: 'Get written terms for AI red-flag check',
      whyItMatters:
          'Risky clauses and vague deposit terms need catching before you pay '
          'or lock a move-in date — a generic template from the web is not enough.',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'Written terms checked',
      learnBody:
          'Ask them for the actual written terms they are being asked to accept '
          '(draft AST / tenancy, offer + proposed clauses, or holding-deposit '
          'terms from the real landlord or agent) — not a random sample template. '
          'Upload under this step or Workspace → Documents → Housing lease / '
          'tenancy. When they say it is uploaded — or the vault already has the '
          'file — scan with analyse_workspace_document mode=lease_review and give '
          'Path A red-flag feedback in chat (assistive only — not legal advice; '
          'never say they should or should not sign; no review button). Halls / '
          'hostel with no private tenancy: confirm that in Draft instead of '
          'inventing a file. Do NOT pitch paid advisers or that “the team will '
          'approve your lease.” If they clearly ask for a human check or sound '
          'stuck getting someone to look at it, point once to Lounge → Private AI '
          'for Path A support (how Documents work, what to ask, official GOV.UK / '
          'Shelter links) — staff may reply there; that is support, not legal '
          'sign-off. Then note concerns in Draft.',
      openingAsk:
          'Do you have the real written terms you are being asked to sign or '
          'pay against — or are you in halls/hostel with no private lease?',
      collectFields: ['otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-fx-transfer',
      stageId: 'stage-3',
      title: 'Protect money from exchange-rate swings',
      whyItMatters:
          'Visa waits can last months; a weaker rate can shrink the landing budget '
          'below what you planned.',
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
          'regulated providers — do not pick a brand for them. Link this plan '
          'to the next cash-budget step.',
      openingAsk:
          'How will you handle exchange-rate risk if the wait runs for months — buffer, earlier transfer, or both?',
      collectFields: ['fundingSource', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-landing-cash',
      stageId: 'stage-3',
      title: '90-day landing cash plan',
      whyItMatters:
          'Arrival week fails when the cash buffer for deposit, travel, and setup is vague.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Landing cash planned',
      learnBody:
          'Build a first-90-days cash plan (Draft) that already includes the FX '
          'buffer or transfer plan from the previous step. Cover cash lines — '
          'rent/deposit or first housing, food, SIM, toiletries, emergency '
          'float, one temporary night if keys slip, and the FX contingency so a '
          'weaker rate does not leave them short. Match extras to THEIR pathway '
          '(e.g. orientation / campus card on Student; first-week commute on '
          'Worker) without pitching another pathway. Watch-fors — deposit '
          'before verified viewing. Airport→housing routing comes later '
          '(Citymapper / Tube). Do NOT re-list TB/VAC/visa appointments that are '
          'already booked or done. No Meet & Greet / partner products.',
      openingAsk:
          'With your FX plan in mind, how are you sizing the first weeks of cash — rent, food, SIM, emergency float, and rate buffer?',
    ),
    const JourneyTaskDef(
      id: 's3-housing-move-in',
      stageId: 'stage-3',
      title: 'Confirm housing move-in date',
      whyItMatters:
          'Landing before keys or hostel check-in wastes money on emergency nights.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Move-in date set',
      learnBody:
          'Only after housing search, the overseas scam checklist, written-terms '
          'AI check (or halls skip), and cash/FX are realistic: get the house, '
          'halls, or hostel available-from / move-in (or check-in) date in '
          'writing. Prefer landing about one or two days after that date so keys '
          'or check-in are ready — not the night before. Note who meets you or '
          'how you collect keys, early/late check-in fees, and a backup night if '
          'keys slip. Reply with the date for the calendar. Do not invent Meet & '
          'Greet or partner pickup products.',
      openingAsk:
          'Now that housing is lined up, what is the written available-from / move-in date?',
      collectFields: ['timelineNote', 'otherNote'],
    ),
    const JourneyTaskDef(
      id: 's3-flights-book',
      stageId: 'stage-3',
      title: 'Book your flight',
      whyItMatters:
          'Arrival week fails when flights are left late or land before housing is ready.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Flight booked',
      learnBody:
          'Book only after move-in / available-from is confirmed. Time the flight '
          'to land about one or two days after keys or check-in open — not the '
          'night before. Prepare briefly on flight timing vs housing, then instruct '
          'them to book or hold and reply with the travel date or booking reference '
          'for a 2-day calendar reminder. Do NOT re-ask to book a TB test or VAC — '
          'those belong on earlier appointment steps (already CLOSED if verified). '
          'Check baggage allowance against what they will carry on Tube/bus later.',
      openingAsk:
          'Have you booked or held a flight that lands about one or two days after your move-in date?',
    ),
    const JourneyTaskDef(
      id: 's3-travel-day',
      stageId: 'stage-3',
      title: 'Travel-day pack and landing float',
      whyItMatters:
          'Missing documents, a dead phone, or no contactless card can strand someone at the airport.',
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
      whyItMatters:
          'Black cabs and touts can wipe a week of landing cash in one ride.',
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
      whyItMatters:
          'Stage 4 settle steps start only once you have landed and reached your place.',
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
  static final _stage4 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's4-learn-arrival',
      stageId: 'stage-4',
      title: 'First 90 days briefing',
      whyItMatters:
          'Legal ID, healthcare, banking, and move-in settlement come before '
          'optimisation.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You marked arrived at the end of Stage 3. Now complete digital '
          'status, GP, bank and tax ID, and your move-in day pack (overseas '
          'housing safety and written-terms AI check were Stage 3). Check '
          'high-stakes documents against official guidance. If landlords or the '
          'NHS delay you, move calendar dates.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-citizen-learn-arrival',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'Citizen first 90 days briefing',
      whyItMatters:
          'Citizens skip eVisa setup — focus on NI, GP, bank, tax, and move-in '
          'settlement.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You marked arrived at the end of Stage 3. Reclaim or confirm your '
          'National Insurance number, register with a GP, open a UK bank '
          'account, and complete your move-in day pack (overseas housing safety '
          'and written-terms AI check were Stage 3). Check high-stakes contracts '
          'against official guidance.',
    ),
    const JourneyTaskDef(
      id: 's4-arrival-track',
      stageId: 'stage-4',
      title: 'Choose arrival track: solo vs family',
      whyItMatters:
          'Family arrivals need school and childcare steps solo arrivals do not.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'arrival_track',
      setsTrackValue: 'solo',
    ),
    const JourneyTaskDef(
      id: 's4-digital-status',
      stageId: 'stage-4',
      title: 'Digital status and ID setup',
      whyItMatters: 'eVisa and share code mistakes block work and rent.',
      kind: JourneyTaskKind.submitText,
      excludedPathways: ['britishCitizen'],
      learnBody: 'Cover eVisa and share code setup.',
    ),
    const JourneyTaskDef(
      id: 's4-citizen-ni-id',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'National Insurance and citizen ID setup',
      whyItMatters:
          'Payroll and tax need a valid NI number — reclaim or apply early if '
          'you never worked in the UK.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover reclaiming or applying for NI.',
    ),
    const JourneyTaskDef(
      id: 's4-healthcare',
      stageId: 'stage-4',
      title: 'Primary healthcare registration',
      whyItMatters:
          'GP and insurance registration protect you in the first weeks.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover GP registration and any insurance.',
    ),
    const JourneyTaskDef(
      id: 's4-financial-rails',
      stageId: 'stage-4',
      title: 'Financial rails: bank account and tax ID',
      whyItMatters:
          'Without a local account and tax ID, payroll and rent stall.',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Cover bank and tax ID progress. If you have no fixed address yet, ask '
          'about accounts that accept an introduction letter from your university '
          'or employer with your passport and eVisa details.',
    ),
    const JourneyTaskDef(
      id: 's4-citizen-electoral-roll',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'Electoral roll and proof-of-address pack',
      whyItMatters:
          'Electoral roll registration strengthens credit build and proves '
          'address for landlords and banks.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover electoral roll and proof of address.',
    ),
    // Why: formal written-terms AI review moved to Stage 3 `s3-housing-lease`.
    // This id stays on Stage 4 as post-arrival settlement (prefix rule + progress).
    const JourneyTaskDef(
      id: 's4-housing',
      stageId: 'stage-4',
      title: 'Move-in day pack',
      whyItMatters:
          'Inventory photos, meter readings, and key contacts protect you when '
          'something goes wrong in week one.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Move-in pack ready',
      learnBody:
          'Written-terms AI review already happened on Stage 3. Now that you '
          'have keys (or halls check-in): take dated photos of the place, note '
          'gas/electric/water meter readings, confirm who holds keys and the '
          'landlord/agent contact, and know which bills start today. Point to '
          'deposit-protection follow-up on the tenancy-rights step. Path A '
          'logistics only — not legal advice. Draft a short move-in pack note.',
      openingAsk:
          'Have you captured inventory photos, meter readings, and key contacts '
          'for your first night?',
      collectFields: ['otherNote'],
    ),
    const JourneyTaskDef(
      id: 's4-family-school',
      stageId: 'stage-4',
      title: 'School placement and childcare accounts',
      whyItMatters: 'Family arrivals need council school steps early.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'arrival_track',
      trackId: 'family',
      learnBody: 'Cover school and childcare.',
    ),
    const JourneyTaskDef(
      id: 's4-advisor-lease',
      stageId: 'stage-4',
      title: 'Advisor checkpoint: lease or job contract review',
      whyItMatters:
          'Book a human review before you sign irreversible contracts.',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
    const JourneyTaskDef(
      id: 's4-council-tax',
      stageId: 'stage-4',
      title: 'Register for Council Tax',
      whyItMatters:
          'You may be liable from the day you move in, and unpaid bills lead to penalties.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Contact your local council when you move in to register. Ask about discounts or exemptions, for example for full-time students. Check the current rule on GOV.UK.',
      openingAsk:
          'Have you registered with your local council yet?',
    ),
    const JourneyTaskDef(
      id: 's4-tv-licence',
      stageId: 'stage-4',
      title: 'Check if you need a TV Licence',
      whyItMatters:
          'You need one to watch live TV or use BBC iPlayer, and shared houses can differ.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check the current TV Licensing rules, including shared houses with separate tenancies and student halls.',
      openingAsk:
          'Do you watch live TV or BBC iPlayer at your address?',
    ),
    const JourneyTaskDef(
      id: 's4-driving-licence',
      stageId: 'stage-4',
      title: 'Use or exchange your driving licence',
      whyItMatters:
          'Some foreign licences can be exchanged without a test, and others can be used only for a limited time.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check the rules for your licence: whether you can exchange it, how long you can drive on it, and when you must take UK tests. Check the current rule on GOV.UK.',
      openingAsk:
          'Which country issued your licence, and when did you arrive?',
    ),
    const JourneyTaskDef(
      id: 's4-dentist',
      stageId: 'stage-4',
      title: 'Register with a dentist',
      whyItMatters:
          'NHS dental places are limited and registration is not automatic.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Search for NHS practices taking new patients and call several. Ask about waiting times and costs, and about urgent care in the meantime.',
      openingAsk:
          'Have you looked for an NHS dentist near you?',
    ),
    const JourneyTaskDef(
      id: 's4-utilities',
      stageId: 'stage-4',
      title: 'Set up utilities and broadband',
      whyItMatters:
          'Gas, electricity, water and broadband must be opened or transferred when you move in.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Take meter readings on day one, find out which suppliers serve your address, and open or transfer each account. Check whether any bills are included in your rent.',
      openingAsk:
          'Which utilities are included in your rent and which do you need to open?',
    ),
    const JourneyTaskDef(
      id: 's4-tenancy-rights',
      stageId: 'stage-4',
      title: 'Know your tenancy rights and deposit protection',
      whyItMatters:
          'Your deposit and your home are protected only if your landlord follows the rules.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check that your deposit is placed in an approved protection scheme and that you receive the details. Understand right-to-rent checks and notice rules, and know where to get help. Check the current rule on GOV.UK.',
      openingAsk:
          'Has your landlord told you which scheme protects your deposit?',
    ),
    const JourneyTaskDef(
      id: 's4-mobile-phone',
      stageId: 'stage-4',
      title: 'Get a UK mobile number',
      whyItMatters:
          'Banks, GPs and employers often need a UK number to verify you.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare pay-as-you-go and contract options and start with the one you can set up fastest. Keep the number for banking, the NHS and job applications.',
      openingAsk:
          'Do you have a UK number yet?',
    ),
    const JourneyTaskDef(
      id: 's4-scam-housing-job',
      stageId: 'stage-4',
      title: 'Avoid housing and job scams after arrival',
      whyItMatters:
          'In-UK hunting still attracts advance-fee and fake job offers — this '
          'is a refresh after the Stage 3 overseas search checklist.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'You already covered overseas search safety on Stage 3. Now, for any '
          'new in-UK housing or job offer: never pay a deposit or send ID before '
          'you have seen a property in person or on a verified video call with a '
          'real agent/landlord. Treat work-from-home offers that ask for money '
          'or your passport as scams, and report them. Point to Action Fraud / '
          'GOV.UK where useful — never invent fees.',
      openingAsk:
          'Has anyone in the UK asked you to pay before a viewing, or sent a job '
          'offer that felt odd?',
    ),
    const JourneyTaskDef(
      id: 's4-scam-remittance',
      stageId: 'stage-4',
      title: 'Avoid money transfer and investment scams',
      whyItMatters:
          'Offers to double your money or cheap off-market rates can cost you everything.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Use regulated providers and compare fees. Be wary of crypto offers, off-book exchange rates and urgent loans, and report them.',
      openingAsk:
          'Have you been offered a way to send or grow money that sounded too good?',
    ),
    const JourneyTaskDef(
      id: 's4-students-campus-first',
      stageId: 'stage-4',
      pathwayScope: 'students',
      title: 'Campus settle and scam-safe housing week',
      whyItMatters:
          'Halls or private housing in week one decides safety, deposit risk, and how fast you can start studying.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm halls or a scam-safe private place, never pay a deposit before a verified viewing, and list campus essentials '
          '(ID, bank intro letter, GP). Check current housing rights on GOV.UK. This is logistics help — not a housing marketplace.',
      openingAsk:
          'Where are you sleeping this week, and have you paid any deposit yet?',
    ),
  ];

  // —— Stage 5 (shared) ——
  static final _stage5 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's5-learn-career',
      stageId: 'stage-5',
      title: 'Career acceleration briefing',
      whyItMatters:
          'Local CV norms, tax codes, and visa-legal side income differ from home.',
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
      whyItMatters:
          'As a citizen you are not visa-capped — still fix UK CV norms, tax '
          'codes, and credit before optimising income.',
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
      whyItMatters:
          'Corporate or clinical work versus contracting changes tax and visa rules.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'career_track',
      setsTrackValue: 'corporate_clinical',
    ),
    const JourneyTaskDef(
      id: 's5-cv',
      stageId: 'stage-5',
      title: 'Local CV and LinkedIn localisation',
      whyItMatters:
          'Home-country CVs often undersell experience in UK metrics.',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'CV localised',
      learnBody: 'Note CV and LinkedIn changes, then upload your updated CV.',
    ),
    const JourneyTaskDef(
      id: 's5-license',
      stageId: 'stage-5',
      title: 'License conversion and onboarding plan',
      whyItMatters:
          'Trainee versus full salary often hinges on completing conversion steps.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover licence conversion steps and dates.',
    ),
    const JourneyTaskDef(
      id: 's5-credit',
      stageId: 'stage-5',
      title: 'Credit score engine checklist',
      whyItMatters:
          'Electoral roll and rental reporting accelerate credit history.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover credit-building steps.',
    ),
    const JourneyTaskDef(
      id: 's5-tax-code',
      stageId: 'stage-5',
      title: 'Workplace rights and tax code audit',
      whyItMatters: 'Emergency tax codes quietly cut take-home pay.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover your tax code and payslips.',
    ),
    const JourneyTaskDef(
      id: 's5-students-work-rules',
      stageId: 'stage-5',
      pathwayScope: 'students',
      title: 'Student work hours and government rules',
      whyItMatters:
          'Term-time and holiday hour limits are conditions of stay — breaking them risks your visa.',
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
      whyItMatters:
          'Waiting until final year for applications wastes term-time networking and part-time experience.',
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
      whyItMatters:
          'Societies, hackathons, and employer events build the UK network that helps you stay after study.',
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
      whyItMatters:
          'Sponsoring employers shortlist clear UK-ready profiles — projects, LinkedIn, and role fit beat cold CVs.',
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
      whyItMatters:
          'Some visas restrict self-employment — check before you trade.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      excludedPathways: ['britishCitizen'],
      learnBody: 'Cover side income rules for your visa.',
    ),
    const JourneyTaskDef(
      id: 's5-citizen-self-employment',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Self-employment / contracting plan (citizen)',
      whyItMatters:
          'Citizens can trade freely — still register correctly with HMRC and '
          'keep corridor tax residency clear.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      learnBody: 'Cover HMRC registration and contracting.',
    ),
    const JourneyTaskDef(
      id: 's5-citizen-dual-tax',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Dual-country tax residency worksheet',
      whyItMatters:
          'Days in the UK versus abroad decide UK tax residency — capture a '
          'simple day-count before year-end surprises.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover day-counts and residency.',
    ),
    const JourneyTaskDef(
      id: 's5-advisor-tax',
      stageId: 'stage-5',
      title: 'Advisor checkpoint: tax structuring',
      whyItMatters:
          'Cross-border tax advice needs a human advisor. Book a session before '
          'restructuring income across corridors.',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
    const JourneyTaskDef(
      id: 's5-pension',
      stageId: 'stage-5',
      title: 'Understand workplace pension enrolment',
      whyItMatters:
          'You may be enrolled automatically, and opting out can mean losing employer contributions.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Find out whether your employer enrols you automatically, what comes out of your pay, and what happens if you opt out. Check the current rule on GOV.UK.',
      openingAsk:
          'Has your employer told you about a workplace pension?',
    ),
    const JourneyTaskDef(
      id: 's5-payslip',
      stageId: 'stage-5',
      title: 'Read your payslip deductions',
      whyItMatters:
          'Tax, National Insurance, pension and loan deductions decide your take-home pay.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Go through each line of your payslip and note what each deduction is for. Query anything you do not recognise with payroll.',
      openingAsk:
          'Which lines on your payslip are you unsure about?',
    ),
    const JourneyTaskDef(
      id: 's5-self-assessment',
      stageId: 'stage-5',
      title: 'Register for Self Assessment',
      whyItMatters:
          'If you work for yourself, you must register on time and file a return.',
      kind: JourneyTaskKind.learn,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      excludedPathways: ['britishCitizen'],
      learnBody:
          'Check when you must register with HMRC and file a return, and what records to keep. Check the current rule on GOV.UK. If you are on a visa, confirm self-employment is allowed first.',
      openingAsk:
          'When did you start earning outside payroll?',
    ),
  ];

  // —— Stages 6–7 education-only ——
  static final _stage6Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's6-remittance-edu',
      stageId: 'stage-6',
      title: 'Regulated remittance education',
      whyItMatters:
          'Sending money home safely starts with regulated corridors.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Use regulated providers, compare total fees, and keep receipts. '
          'Avoid informal cash swaps that can freeze bank accounts.',
      badgeOnVerify: 'Remittance aware',
    ),
    const JourneyTaskDef(
      id: 's6-family-sponsor',
      stageId: 'stage-6',
      title: 'Family sponsorship threshold worksheet',
      whyItMatters:
          'Sponsor income rules change — know when reunification is realistic.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover current salary and dependents.',
    ),
    const JourneyTaskDef(
      id: 's6-ilr-tracker',
      stageId: 'stage-6',
      title: 'ILR / citizenship absence log',
      whyItMatters:
          'Exceeding absence limits can reset settlement clocks.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Settlement tracker started',
      excludedPathways: ['britishCitizen'],
      learnBody: 'Cover trips outside the country.',
    ),
    const JourneyTaskDef(
      id: 's6-citizen-sponsor-family',
      stageId: 'stage-6',
      pathwayScope: 'britishCitizen',
      title: 'Sponsoring family as a British citizen',
      whyItMatters:
          'Citizen sponsors face income thresholds and evidence rules that '
          'differ from your own Right of Abode.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen sponsor plan started',
      learnBody: 'Cover sponsor income and evidence.',
    ),
    const JourneyTaskDef(
      id: 's6-learn-family',
      stageId: 'stage-6',
      title: 'Cross-border family briefing',
      whyItMatters:
          'Supporting parents at home and bringing a spouse use different money and visa rules.',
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
      whyItMatters:
          'Supporting relatives abroad and sponsoring a partner use different '
          'money and Home Office rules.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Track monthly support after UK bills, sponsor income thresholds, '
          'and evidence of relationship and accommodation. Check current rules '
          'on GOV.UK.',
    ),
    const JourneyTaskDef(
      id: 's6-child-benefit',
      stageId: 'stage-6',
      title: 'Check Child Benefit eligibility',
      whyItMatters:
          'Eligibility can depend on your immigration status and visa conditions.',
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
      whyItMatters:
          'Moving between schools, or to secondary school, has set deadlines.',
      kind: JourneyTaskKind.learn,
      trackKey: 'arrival_track',
      trackId: 'family',
      learnBody:
          'Note application deadlines for your local council, how in-year transfers work, and which documents are needed.',
      openingAsk:
          'Which school year is each child in?',
    ),
    const JourneyTaskDef(
      id: 's6-remittance-comparison',
      stageId: 'stage-6',
      title: 'Compare regulated ways to send money home',
      whyItMatters:
          'Fees and exchange rates differ, and regulated providers protect your money.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare providers on fee, exchange rate, speed and regulation for sending money to your home country, and check that each provider is authorised.',
      openingAsk:
          'Which providers have you used or been offered?',
    ),
    const JourneyTaskDef(
      id: 's6-scam-investment',
      stageId: 'stage-6',
      title: 'Avoid investment scams at home and abroad',
      whyItMatters:
          'Promised guaranteed returns are the most common sign of an investment scam.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Check that an investment or property seller is regulated and real before you pay, and never rely on promises of guaranteed returns.',
      openingAsk:
          'Has anyone pitched you an investment with guaranteed returns?',
    ),
  ];

  static final _stage7Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's7-host-wealth',
      stageId: 'stage-7',
      title: 'Host-country wealth building education',
      whyItMatters:
          'ISAs, pensions, and first-home readiness beat high-fee products.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Learn the difference between cash ISA, stocks and shares ISA, and '
          'workplace pension. Emergency fund first, then long-term wrappers. '
          'Verify any adviser is FCA-registered.',
      badgeOnVerify: 'Wealth basics',
    ),
    const JourneyTaskDef(
      id: 's7-home-invest',
      stageId: 'stage-7',
      title: 'Safe home-country investing education',
      whyItMatters:
          'Informal “build for me” deals with relatives are a top diaspora loss.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prefer regulated instruments over cash to a relative. If buying '
          'land or property, use escrow lawyers and titled documentation.',
    ),
    const JourneyTaskDef(
      id: 's7-trade',
      stageId: 'stage-7',
      title: 'Import / export awareness',
      whyItMatters: 'Cross-border trade needs customs compliance.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Map HS codes, partner with licensed freight forwarders, and keep '
          'invoices. Check your leave conditions before starting.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's7-citizen-trade',
      stageId: 'stage-7',
      pathwayScope: 'britishCitizen',
      title: 'Citizen import / export awareness',
      whyItMatters:
          'Citizens can trade without visa caps — customs compliance and '
          'licensed freight still matter.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Map HS codes, partner with licensed freight forwarders, and keep '
          'invoices. Prefer regulated corridors when moving goods between '
          'Nigeria and the UK.',
    ),
    const JourneyTaskDef(
      id: 's7-wealth-plan',
      stageId: 'stage-7',
      title: 'Personal wealth education plan',
      whyItMatters:
          'Write a one-page plan: emergency fund, ISA or pension next step, '
          'and what you will fund carefully at home.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Wealth plan drafted',
      learnBody: 'Cover your wealth goals and risk comfort in one short page.',
    ),
    const JourneyTaskDef(
      id: 's7-citizen-wealth-plan',
      stageId: 'stage-7',
      pathwayScope: 'britishCitizen',
      title: 'Returning-citizen wealth education plan',
      whyItMatters:
          'Capture ISA and pension steps plus any Nigeria assets you will keep '
          'or exit.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen wealth plan drafted',
      learnBody: 'Cover ISA, pension, and home-country assets.',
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
      whyItMatters:
          'A clear first picture of entry category, documents, and timeline '
          'stops expensive false starts.',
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
      whyItMatters:
          'Fake agents and document fraud are common on relocation journeys.',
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
      whyItMatters:
          'Shared passport scans and WhatsApp “agent” chats leak identity data.',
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
      whyItMatters:
          'Tax residence, tenancy end dates, and NHS / bank closures often lag '
          'the flight booking and create surprise bills.',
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
      whyItMatters:
          'Citizen return still needs valid travel docs, arrival plans, and '
          'local admin — citizenship alone is not a finished plan.',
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
      whyItMatters:
          'Course choice and enrolment windows drive housing and entry timing.',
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
      whyItMatters:
          'Vague “come and start” messages without a written role create risk.',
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
      whyItMatters:
          'Who moves when, and who stays first, drives housing and school timing.',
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
      whyItMatters:
          'Clear visit purpose and return plans reduce border stress and scam risk.',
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
      whyItMatters:
          'Cash runway and recognised credentials decide whether the move is '
          'sustainable in the first months.',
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
      whyItMatters:
          'Naira/sterling swings can shrink a carefully planned landing budget.',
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
      whyItMatters:
          'Employers and schools often need attested or recognised certificates.',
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
      whyItMatters:
          'Gaps in cover in the first weeks can turn a minor illness into a crisis.',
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
      whyItMatters:
          'Sea freight timing and customs paperwork often overrun optimistic calendars.',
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
      whyItMatters:
          'Shipping, temporary housing, and school timing often dominate '
          'returnee stress more than paperwork.',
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
      whyItMatters:
          'Fee deadlines and scholarship gaps decide whether enrolment is realistic.',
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
      whyItMatters:
          'Start date, pay cadence, and relocation support change your cash runway.',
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
      whyItMatters:
          'Submitting incomplete or outdated applications wastes fees and time.',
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
      whyItMatters:
          'Unofficial “fast track” sellers are a common relocation scam.',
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
      whyItMatters:
          'Flights, airport pickup, and first-night housing still need a plan '
          'even without a visa route.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm travel dates, who meets you, and first-night housing. Keep '
          'digital and paper copies of identity documents separately.',
      openingAsk:
          'What is your intended arrival city, and who meets you at the airport?',
      badgeOnVerify: 'Citizen travel plan',
    ),
    const JourneyTaskDef(
      id: 's3-ng-dest-temp-housing',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'First-night and temporary housing',
      whyItMatters:
          'Landing without a confirmed first night creates safety and scam risk.',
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
      id: 's3-ng-dest-pack-docs',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Travel-day document pack',
      whyItMatters:
          'Missing paper or digital copies at the border wastes hours.',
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
      id: 's3-ng-dest-landing-cash',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Landing cash and FX contingency',
      whyItMatters:
          'Card failures and FX swings are common in the first 72 hours.',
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
      whyItMatters:
          'Flights should follow housing and entry readiness — not lead them.',
      kind: JourneyTaskKind.submitText,
      learnBody:
          'Book only when first-night housing and entry readiness are clear. '
          'Capture itinerary dates in Draft and add a Workspace calendar event '
          'when booked. Prefer reputable airlines / agents.',
      openingAsk:
          'Have you booked — and what are the arrival date and airport?',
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
      whyItMatters:
          'Housing and flights only make sense after enrolment windows are real.',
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
      whyItMatters:
          'Start dates drive housing near work and first-pay runway.',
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
      id: 's3-ng-dest-scam-agents',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Agent and document scam check before travel',
      whyItMatters:
          'Last-minute “airport fixer” and document offers spike before departure.',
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
      id: 's3-ng-dest-confirm-arrived',
      stageId: 'stage-3',
      destinationScope: 'NG',
      title: 'Confirm arrived in Nigeria',
      whyItMatters:
          'Marking arrived unlocks first-90-day settlement steps.',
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
      whyItMatters:
          'Banking, housing, power/internet, and local safety routines decide '
          'whether the first quarter feels stable.',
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
      whyItMatters:
          'Family arrivals need school and childcare steps solo arrivals do not.',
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
      whyItMatters:
          'Without a working number and power plan, banking and work stall.',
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
      whyItMatters:
          'NIN and related registrations unlock banking, SIM, and many services.',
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
      whyItMatters:
          'Rushed tenancy or informal cash deals create avoidable loss.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Compare bank account requirements on official bank pages. For '
          'housing, prefer written agreements and avoid large cash deposits '
          'without receipts. Verify any agent claims independently.',
      openingAsk:
          'Will you open a local account first, or lock housing first?',
      badgeOnVerify: 'Banking & housing brief',
    ),
    const JourneyTaskDef(
      id: 's4-ng-dest-tax-tin',
      stageId: 'stage-4',
      destinationScope: 'NG',
      title: 'Tax ID / TIN awareness',
      whyItMatters:
          'Payroll and freelancing often need a local tax ID early.',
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
      whyItMatters:
          'Knowing where to go for care in week one reduces panic in a crisis.',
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
      whyItMatters:
          'Verbal-only rentals are a common source of loss for returnees and newcomers.',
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
      whyItMatters:
          'Power, water, waste, and wasteful informal “fixers” drain early cash.',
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
      whyItMatters:
          'Licence conversion and safe transport choices affect first-month costs.',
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
      whyItMatters:
          'Advance-fee housing and “pay to start” job offers target newcomers.',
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
      whyItMatters:
          'NIN, tax, and local registrations often need updating after years abroad.',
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
      whyItMatters:
          'ID cards, housing near campus, and orientation windows set the term up.',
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
      whyItMatters:
          'Local contracts, tax registration, and scam-safe job offers decide early income safety.',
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
      whyItMatters:
          'UK-formatted CVs often miss local expectations and contact norms.',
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
      whyItMatters:
          'Misreading payslips and tax registration creates avoidable debt.',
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
      whyItMatters:
          '“Guaranteed” side hustles and advance-fee schemes target returnees.',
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
      whyItMatters:
          'UK and Nigerian tax touchpoints often overlap in the year of return.',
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
      whyItMatters:
          'Work rules and campus career timing differ by school and programme.',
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
      whyItMatters:
          'School calendars and family registrations are easier when planned before the rush.',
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
      whyItMatters:
          'Missing transcripts and immunisation records delay enrolment.',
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
      whyItMatters:
          'Informal transfer pitches and “agent” FX deals create family money risk.',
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
      whyItMatters:
          'Land and “family investment” WhatsApp pitches commonly target diaspora returnees.',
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
      whyItMatters:
          'Investment and “guaranteed return” pitches are a common diaspora risk.',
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
      whyItMatters:
          'Investing before a cash buffer amplifies power, health, and job shocks.',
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
      whyItMatters:
          'Unregulated “high yield” products are a frequent diaspora loss vector.',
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
      whyItMatters:
          'Practising a clear “no” reduces pressure from friends-of-friends pitches.',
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
