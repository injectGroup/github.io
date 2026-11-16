import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Static Journey curriculum: all pathways × stages 1–7 (stubs for scaffold).
///
/// Copy contract (one job per surface — say each point once):
/// - [JourneyStageDef.summary] / [JourneyTaskDef.whyItMatters]: purpose only
/// - [JourneyTaskDef.learnBody]: unique step content only (no chat/profile CTA)
/// - Chat invite lives in the task-sheet greeting / companion, not repeated here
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
      title: 'Application, visa and pre-departure',
      summary:
          'File the application, pass the pre-visa advisor check, and prepare arrival.',
    ),
    JourneyStageDef(
      id: 'stage-4',
      number: 4,
      title: 'First 90 days',
      summary: 'Legal setup, healthcare, banking, and safe housing after arrival.',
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
  ];

  static List<JourneyTaskDef> tasksFor({
    required MigrationPathway? pathway,
    Map<String, String> selectedTracks = const {},
  }) {
    return allTasks
        .where((t) => t.matchesPathway(pathway) && t.matchesTracks(selectedTracks))
        .toList();
  }

  // —— Stage 1 ——
  static final _stage1 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's1-learn-overview',
      stageId: 'stage-1',
      title: 'How this journey works',
      whyItMatters:
          'You move stage by stage so each answer builds a clearer plan for you.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm you understand the stages ahead. Say what is still unclear — '
          'for example how firm your timeline is, or whether other destinations '
          'should be considered if they fit better.',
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
    const JourneyTaskDef(
      id: 's1-workers-track-choice',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Choose your path',
      whyItMatters:
          'Finding a sponsor directly or taking exams first changes time and money.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'route_track',
      setsTrackValue: 'exam_first',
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
          'Cover your business idea, stage, and any endorsing bodies you are considering.',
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
    ),
  ];

  // —— Stage 2 ——
  static final _stage2 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's2-learn-funding',
      stageId: 'stage-2',
      title: 'Funding and credentialing briefing',
      whyItMatters:
          'Money and proofs come before you spend on exams or agencies.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Decide how you will fund this move and which credentials or English '
          'steps are still open. Then complete a budget or proof-of-funds plan '
          'and choose a funding track. Credential tasks follow your pathway.',
    ),
    const JourneyTaskDef(
      id: 's2-budget-calculator',
      stageId: 'stage-2',
      title: 'Relocation budget and runway calculator',
      whyItMatters:
          'Your runway shows whether you can self-fund soon or need a longer capital plan.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'funding_track',
      setsTrackValue: 'self_funded',
    ),
    const JourneyTaskDef(
      id: 's2-funding-self',
      stageId: 'stage-2',
      title: 'Self-funded fast-track checklist',
      whyItMatters:
          'When runway covers most costs, prioritise exams and matching.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'self_funded',
      learnBody:
          'Cover exam dates, agency or sponsor matching, and any deadline reminders you need.',
    ),
    const JourneyTaskDef(
      id: 's2-funding-capital',
      stageId: 'stage-2',
      title: 'Capital and sponsorship plan',
      whyItMatters:
          'When monthly savings are low, plan micro-savings, grants, and ethical recruiter support.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'capital_sponsorship',
      learnBody: 'Cover savings targets, grants, and recruiter options.',
    ),
    const JourneyTaskDef(
      id: 's2-workers-english',
      stageId: 'stage-2',
      pathwayScope: 'workers',
      title: 'English test and regulatory pin plan',
      whyItMatters:
          'English scores and regulatory pins have expiry windows.',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'Credentials planned',
      learnBody:
          'Name which English test and pin you need, then upload your plan or evidence.',
    ),
    const JourneyTaskDef(
      id: 's2-students-pof',
      stageId: 'stage-2',
      pathwayScope: 'students',
      title: 'Tuition and proof-of-funds (28-day) plan',
      whyItMatters:
          'Student finance evidence must match current maintenance rules.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover tuition, living costs, and the 28-day funds rule.',
    ),
    const JourneyTaskDef(
      id: 's2-asylum-evidence',
      stageId: 'stage-2',
      pathwayScope: 'asylum',
      title: 'Chronological evidence and personal statement',
      whyItMatters:
          'A clear timeline strengthens screening and legal referrals.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover your timeline and statement draft.',
    ),
    const JourneyTaskDef(
      id: 's2-family-maintenance',
      stageId: 'stage-2',
      pathwayScope: 'family',
      title: 'Co-habitation and financial maintenance vault',
      whyItMatters:
          'Keep proof that your sponsor can maintain the family unit in one place.',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'List which co-habitation and finance proofs you have, then upload them.',
    ),
    const JourneyTaskDef(
      id: 's2-innovator-deck',
      stageId: 'stage-2',
      pathwayScope: 'innovator',
      title: 'Pitch deck, business plan, and recommendation letters',
      whyItMatters:
          'Endorsement packs need a coherent story and third-party letters.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Summarise your deck and letters, then upload the pack.',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-tax-housing',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'UK tax residency and housing runway plan',
      whyItMatters:
          'Citizens still need a clear plan for tax residency days, NI, and '
          'first months of rent.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover tax residency days, NI, and housing runway.',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-shipping',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Shipping belongings and customs plan',
      whyItMatters:
          'Sea freight, air freight, and what you leave behind change cost '
          'and arrival-week stress.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover shipping options and customs.',
    ),
    const JourneyTaskDef(
      id: 's2-citizen-credit-transfer',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Credit history transfer and UK banking prep',
      whyItMatters:
          'Dual nationals often start UK credit from zero — plan reporting and '
          'which bank you will open first.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover credit build and first UK bank.',
    ),
    const JourneyTaskDef(
      id: 's2-ancestry-funds',
      stageId: 'stage-2',
      pathwayScope: 'ancestryYms',
      title: 'Maintenance funds and sponsorship certificate check',
      whyItMatters:
          'Entry clearance needs funds and, where required, a sponsor certificate.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover maintenance funds and any sponsor certificate.',
    ),
    const JourneyTaskDef(
      id: 's2-religious-funds',
      stageId: 'stage-2',
      pathwayScope: 'temporaryReligious',
      title: 'Maintenance and sponsor support plan',
      whyItMatters:
          'Temporary religious roles still need living-cost clarity.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover living costs and sponsor support.',
    ),
    const JourneyTaskDef(
      id: 's2-visitors-bank',
      stageId: 'stage-2',
      pathwayScope: 'visitors',
      title: 'Bank statement audit (lump-sum flags)',
      whyItMatters:
          'Unexplained deposits often cause visitor refusals.',
      kind: JourneyTaskKind.submitFile,
      learnBody:
          'Note recent large deposits, then upload statements for review.',
    ),
    const JourneyTaskDef(
      id: 's2-other-funds',
      stageId: 'stage-2',
      pathwayScope: 'other',
      title: 'Open funding and document plan',
      whyItMatters:
          'Capture what you can fund and which documents you already hold.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover funding and documents you already hold.',
    ),
  ];

  // —— Stage 3 ——
  static final _stage3 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's3-learn-visa',
      stageId: 'stage-3',
      title: 'Visa filing and pre-departure briefing',
      whyItMatters: 'Mistakes at this stage waste non-refundable fees.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Assemble your dossier, book the pre-visa advisor checkpoint, then '
          'plan TB tests, flights, and first-90-days cash. If processing or '
          'appointments slip for reasons outside your control, move calendar dates.',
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
      learnBody: 'List CoS fields that need checking, then upload your dossier.',
    ),
    const JourneyTaskDef(
      id: 's3-students-cas',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'CAS shield and credibility interview prep',
      whyItMatters:
          'Credibility interviews test consistency with your CAS and funds.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover CAS details and practice answers.',
    ),
    const JourneyTaskDef(
      id: 's3-asylum-interview',
      stageId: 'stage-3',
      pathwayScope: 'asylum',
      title: 'Screening interview prep and arrival rights briefing',
      whyItMatters: 'Know your rights pack before screening.',
      kind: JourneyTaskKind.submitText,
      learnBody: 'Cover screening prep and rights.',
    ),
    const JourneyTaskDef(
      id: 's3-family-ihs',
      stageId: 'stage-3',
      pathwayScope: 'family',
      title: 'IHS and biometrics submission pack',
      whyItMatters:
          'Health surcharge and biometrics must match the application.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Cover IHS and biometrics timing, then upload your pack.',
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
      learnBody: 'Cover biometrics and border questions.',
    ),
    const JourneyTaskDef(
      id: 's3-other-dossier',
      stageId: 'stage-3',
      pathwayScope: 'other',
      title: 'Application dossier stub',
      whyItMatters:
          'Keep every document you will show an advisor or officer in one vault.',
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
    const JourneyTaskDef(
      id: 's3-landing-plan',
      stageId: 'stage-3',
      title: 'Flight, TB test, and 90-day landing cash plan',
      whyItMatters:
          'Arrival week fails when cash, TB, or flights are left late.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-departure ready',
      excludedPathways: ['britishCitizen'],
      learnBody: 'Cover flights, TB timing, and landing cash.',
    ),
    const JourneyTaskDef(
      id: 's3-citizen-landing-plan',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Flight and 90-day landing cash plan',
      whyItMatters:
          'Citizen arrivals still fail when flights or cash buffer are left late.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen pre-departure ready',
      learnBody: 'Cover flights and landing cash.',
    ),
  ];

  // —— Stage 4 (shared) ——
  static final _stage4 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's4-learn-arrival',
      stageId: 'stage-4',
      title: 'First 90 days briefing',
      whyItMatters:
          'Legal ID, healthcare, banking, and housing come before optimisation.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Mark yourself as arrived to unlock this stage. Complete digital '
          'status, GP, bank and tax ID, and a lease review. Book the lease or '
          'contract advisor checkpoint for high-stakes documents. If landlords '
          'or the NHS delay you, move calendar dates.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's4-citizen-learn-arrival',
      stageId: 'stage-4',
      pathwayScope: 'britishCitizen',
      title: 'Citizen first 90 days briefing',
      whyItMatters:
          'Citizens skip eVisa setup — focus on NI, GP, bank, tax, and a safe lease.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Mark yourself as arrived. Reclaim or confirm your National Insurance '
          'number, register with a GP, open a UK bank account, and review any '
          'lease before you sign. Book the lease advisor checkpoint for '
          'high-stakes contracts.',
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
      learnBody: 'Cover bank and tax ID progress.',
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
    const JourneyTaskDef(
      id: 's4-housing',
      stageId: 'stage-4',
      title: 'Scam-free housing and lease review',
      whyItMatters:
          'Risky clauses need catching early; advisors review high-stakes leases.',
      kind: JourneyTaskKind.submitFile,
      learnBody: 'Summarise the lease concerns, then upload it for review.',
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
          'absence days for ILR. Book an advisor for personalised strategy.',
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
          'and evidence of relationship and accommodation. Book an advisor for '
          'personalised strategy.',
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
}
