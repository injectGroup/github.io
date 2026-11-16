import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Static Journey curriculum: all pathways × stages 1–7 (stubs for scaffold).
class JourneyCatalog {
  JourneyCatalog._();

  static const stages = <JourneyStageDef>[
    JourneyStageDef(
      id: 'stage-1',
      number: 1,
      title: 'First steps to travelling and living abroad',
      summary:
          'Learn how the journey works, check you are eligible, and choose the right path.',
    ),
    JourneyStageDef(
      id: 'stage-2',
      number: 2,
      title: 'Capital, funding and credentialing',
      summary: 'Build funding plan and gather credentials / English evidence.',
    ),
    JourneyStageDef(
      id: 'stage-3',
      number: 3,
      title: 'Application, visa and pre-departure',
      summary: 'File the application, pass the pre-visa advisor check, prepare arrival.',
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
          'Education on family support, sponsorship thresholds, and settlement tracking (no remittance product).',
      educationOnly: true,
    ),
    JourneyStageDef(
      id: 'stage-7',
      number: 7,
      title: 'Diaspora wealth and trade',
      summary:
          'Education on host-country wealth and careful home-country investing (no marketplace).',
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
          'You move forward by completing tasks. Some help you learn, others ask for secure uploads, and some use AI to check you are on the right track.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Before you make any big decisions, you can book an Advisor checkpoint to get a human expert to review your plans. Stages 6 and 7 are coming soon.',
      badgeOnVerify: 'Journey started',
    ),
    // Workers
    const JourneyTaskDef(
      id: 's1-workers-credential-audit',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Check your qualifications and salary',
      whyItMatters:
          'We will check if your skills and expected pay meet the Skilled Worker visa rules before you spend any money on exams or recruiters.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-workers-track-choice',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Choose your path',
      whyItMatters:
          'Decide between finding a sponsor directly or taking exams first. Each path takes a different amount of time and money.',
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
          'We will help you see if your chosen course leads to good work opportunities after you graduate, making sure your tuition fees are a smart investment.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-students-track',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Choose your study path',
      whyItMatters:
          'Decide if you want to focus on a high-demand career (like STEM) or research. Your choice affects how you fund your studies and your visa options.',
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
          'We will help you document your situation safely and let you know if you need free legal advice.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-asylum-track',
      stageId: 'stage-1',
      pathwayScope: 'asylum',
      title: 'Choose your claim path',
      whyItMatters:
          'Whether you are applying from inside the country, through a resettlement scheme, or for a humanitarian visa, we will show you exactly what evidence you need.',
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
          'We will make sure your sponsor meets the income rules and that you have the right proof of your relationship before you apply.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-family-track',
      stageId: 'stage-1',
      pathwayScope: 'family',
      title: 'Choose your dependent path',
      whyItMatters:
          'Spouses, children, and adult relatives all need to provide different types of documents. We will guide you through what you need.',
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
          'We will match your business profile with the right organisation to support your application before you start building your business plan.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-innovator-track',
      stageId: 'stage-1',
      pathwayScope: 'innovator',
      title: 'Choose your talent path',
      whyItMatters:
          'The rules and timelines for settling permanently are different for Exceptional Talent and Innovator Founder routes. We will help you pick the right one.',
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
          'We will help you confirm you have the right birth certificates or check your ballot results before you pay any fees.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-ancestry-track',
      stageId: 'stage-1',
      pathwayScope: 'ancestryYms',
      title: 'Choose your mobility path',
      whyItMatters:
          'A 2-year Youth Mobility visa requires a different plan compared to an Ancestry visa that leads to settling permanently.',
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
          'passport (or have a Certificate of Entitlement). For example, a '
          'Nigerian passport alone is not enough to board a flight to the UK.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Ensure your British passport is valid for your whole trip. If it '
          'has expired or you do not have one yet, start your application '
          'before booking flights. You can ignore visa checklists — you '
          'already have the right to live here.',
      badgeOnVerify: 'British travel docs checked',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-relocation-priorities',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Choose your relocation plan',
      whyItMatters:
          'Because you do not need a visa, we will focus on sorting out your '
          'housing, taxes, shipping, and setting up your finances.',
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
          'We will give you a clear checklist: sort your documents, find a '
          'place to live, arrange shipping, and then book your flights.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'citizen_track',
      trackId: 'first_move',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-returning-plan',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Returning citizens',
      whyItMatters:
          'If you have lived in the UK before, you might still have a National '
          'Insurance (NI) number, a bank account, or a GP. We will help you '
          'reactivate these before you treat this as a brand-new arrival.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'citizen_track',
      trackId: 'returning',
    ),
    // Temporary religious
    const JourneyTaskDef(
      id: 's1-religious-role',
      stageId: 'stage-1',
      pathwayScope: 'temporaryReligious',
      title: 'Check your role and sponsorship',
      whyItMatters:
          'We will confirm that your temporary role and your sponsor\'s '
          'certificate meet the rules for a religious worker visa.',
      kind: JourneyTaskKind.submitText,
    ),
    // Visitors
    const JourneyTaskDef(
      id: 's1-visitors-purpose',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Check your ties to home',
      whyItMatters:
          'To visit, you need a clear reason for your trip and strong proof '
          'that you will return home (we never advise overstaying your visa).',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-visitors-track',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Choose your visit path',
      whyItMatters:
          'Coming for a holiday, business, or medical reasons? Each type of '
          'visit needs different proof.',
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
          'If you do not know which route is right for you, answer a few '
          'simple questions and we will point you in the right direction.',
      kind: JourneyTaskKind.submitText,
    ),
  ];

  // —— Stage 2 ——
  static final _stage2 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's2-learn-funding',
      stageId: 'stage-2',
      title: 'Funding and credentialing briefing',
      whyItMatters: 'Separates self-funded fast tracks from longer capital / sponsorship plans.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Complete a budget or proof-of-funds plan, then choose a funding track. Credential tasks follow your pathway (English tests, regulatory pins, evidence packs).',
    ),
    const JourneyTaskDef(
      id: 's2-budget-calculator',
      stageId: 'stage-2',
      title: 'Relocation budget and runway calculator',
      whyItMatters:
          'Shows whether you can self-fund soon or need a multi-year capital / sponsorship track.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'funding_track',
      setsTrackValue: 'self_funded',
    ),
    const JourneyTaskDef(
      id: 's2-funding-self',
      stageId: 'stage-2',
      title: 'Self-funded fast-track checklist',
      whyItMatters: 'When runway covers most costs, prioritise exams and agency matching.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'self_funded',
    ),
    const JourneyTaskDef(
      id: 's2-funding-capital',
      stageId: 'stage-2',
      title: 'Capital and sponsorship plan',
      whyItMatters:
          'When monthly savings are low, plan micro-savings, grants, and ethical recruiter support — education only; no remittance product yet.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'funding_track',
      trackId: 'capital_sponsorship',
    ),
    const JourneyTaskDef(
      id: 's2-workers-english',
      stageId: 'stage-2',
      pathwayScope: 'workers',
      title: 'English test and regulatory pin plan',
      whyItMatters: 'NMC/GMC-style pins and English scores have expiry windows.',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'Credentials planned',
    ),
    const JourneyTaskDef(
      id: 's2-students-pof',
      stageId: 'stage-2',
      pathwayScope: 'students',
      title: 'Tuition and proof-of-funds (28-day) plan',
      whyItMatters: 'Student finance evidence must match current maintenance rules.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-asylum-evidence',
      stageId: 'stage-2',
      pathwayScope: 'asylum',
      title: 'Chronological evidence and personal statement',
      whyItMatters: 'A clear timeline strengthens screening and legal referrals.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-family-maintenance',
      stageId: 'stage-2',
      pathwayScope: 'family',
      title: 'Co-habitation and financial maintenance vault',
      whyItMatters: 'Stores proof the sponsor can maintain the family unit.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's2-innovator-deck',
      stageId: 'stage-2',
      pathwayScope: 'innovator',
      title: 'Pitch deck, business plan, and recommendation letters',
      whyItMatters: 'Endorsement packs need a coherent story and third-party letters.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's2-citizen-tax-housing',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'UK tax residency and housing runway plan',
      whyItMatters:
          'Citizens still need a clear plan for tax residency days, NI, and '
          'first months of rent — immigration fees do not apply.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-citizen-shipping',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Shipping belongings and customs plan',
      whyItMatters:
          'Sea freight, air freight, and what you leave behind change cost '
          'and arrival week stress more than any visa fee.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-citizen-credit-transfer',
      stageId: 'stage-2',
      pathwayScope: 'britishCitizen',
      title: 'Credit history transfer and UK banking prep',
      whyItMatters:
          'Dual nationals often start UK credit from zero — plan Experian '
          'Boost / rental reporting and which bank you will open first.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-ancestry-funds',
      stageId: 'stage-2',
      pathwayScope: 'ancestryYms',
      title: 'Maintenance funds and sponsorship certificate check',
      whyItMatters: 'Entry clearance needs funds and, where required, a sponsor certificate.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-religious-funds',
      stageId: 'stage-2',
      pathwayScope: 'temporaryReligious',
      title: 'Maintenance and sponsor support plan',
      whyItMatters: 'Temporary / religious roles still need living-cost clarity.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's2-visitors-bank',
      stageId: 'stage-2',
      pathwayScope: 'visitors',
      title: 'Bank statement audit (lump-sum flags)',
      whyItMatters: 'Unexplained deposits are a common refusal reason for visitors.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's2-other-funds',
      stageId: 'stage-2',
      pathwayScope: 'other',
      title: 'Open funding and document plan',
      whyItMatters: 'Capture what you can fund and what documents you already hold.',
      kind: JourneyTaskKind.submitText,
    ),
  ];

  // —— Stage 3 ——
  static final _stage3 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's3-learn-visa',
      stageId: 'stage-3',
      title: 'Visa filing and pre-departure briefing',
      whyItMatters: 'Errors at this stage waste non-refundable fees.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Assemble your dossier, book the pre-visa advisor checkpoint, then plan TB tests, flights, and first-90-days cash.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-citizen-learn-repatriation',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Citizen repatriation pre-departure briefing',
      whyItMatters:
          'You are not filing a visa — focus on British travel docs, shipping, '
          'flights, and first-90-days cash.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Confirm British passport / Certificate of Entitlement validity for '
          '2026 border rules, finalise shipping, book flights, and land with '
          'enough cash before UK banking is fully set up. Skip CoS/CAS/IHS '
          'checklists — Right of Abode already covers entry.',
    ),
    const JourneyTaskDef(
      id: 's3-workers-cos',
      stageId: 'stage-3',
      pathwayScope: 'workers',
      title: 'CoS verification and visa dossier',
      whyItMatters: 'Mismatched CoS details cause refusals.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's3-students-cas',
      stageId: 'stage-3',
      pathwayScope: 'students',
      title: 'CAS shield and credibility interview prep',
      whyItMatters: 'Credibility interviews test consistency with your CAS and funds.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's3-asylum-interview',
      stageId: 'stage-3',
      pathwayScope: 'asylum',
      title: 'Screening interview prep and arrival rights briefing',
      whyItMatters: 'Know your rights pack before screening.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's3-family-ihs',
      stageId: 'stage-3',
      pathwayScope: 'family',
      title: 'IHS and biometrics submission pack',
      whyItMatters: 'Health surcharge and biometrics must match the application.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's3-innovator-file',
      stageId: 'stage-3',
      pathwayScope: 'innovator',
      title: 'Endorsement application and visa filing',
      whyItMatters: 'Endorsement and visa steps must stay aligned.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's3-ancestry-entry',
      stageId: 'stage-3',
      pathwayScope: 'ancestryYms',
      title: 'Entry clearance and switching strategy',
      whyItMatters: 'Plan the next visa before the current leave expires.',
      kind: JourneyTaskKind.submitText,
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
    ),
    const JourneyTaskDef(
      id: 's3-citizen-advisor-logistics',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Advisor checkpoint: citizen logistics audit',
      whyItMatters:
          'Human review of passport, tax residency plan, and housing runway '
          'before you book non-refundable freight or long leases.',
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
    ),
    const JourneyTaskDef(
      id: 's3-visitors-border',
      stageId: 'stage-3',
      pathwayScope: 'visitors',
      title: 'Biometrics and border officer Q&A prep',
      whyItMatters:
          'Practice answers that match your itinerary. Never work illegally on a visitor visa.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's3-other-dossier',
      stageId: 'stage-3',
      pathwayScope: 'other',
      title: 'Application dossier stub',
      whyItMatters: 'Keep every document you will show an advisor or officer in one vault.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's3-advisor-previsa',
      stageId: 'stage-3',
      title: 'Advisor checkpoint: pre-visa audit',
      whyItMatters:
          'Human review before you pay non-refundable visa fees. Opens Plan or advisor booking.',
      kind: JourneyTaskKind.advisorCheckpoint,
      badgeOnVerify: 'Pre-visa advisor booked',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-landing-plan',
      stageId: 'stage-3',
      title: 'Flight, TB test, and 90-day landing cash plan',
      whyItMatters: 'Arrival week fails when cash, TB, or flights are left late.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-departure ready',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's3-citizen-landing-plan',
      stageId: 'stage-3',
      pathwayScope: 'britishCitizen',
      title: 'Flight and 90-day landing cash plan',
      whyItMatters:
          'Citizen arrivals still fail when flights or cash buffer are left late '
          '— TB/visa steps usually do not apply.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen pre-departure ready',
    ),
  ];

  // —— Stage 4 (shared) ——
  static final _stage4 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's4-learn-arrival',
      stageId: 'stage-4',
      title: 'First 90 days briefing',
      whyItMatters: 'Legal ID, healthcare, banking, and housing come before optimisation.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Mark yourself as arrived to unlock this stage. Complete digital status, GP, bank/tax ID, and a lease review. Book the lease/contract advisor checkpoint for high-stakes documents.',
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
          'number, register with a GP (no IHS), open a UK bank account, and '
          'review any lease before you sign. Book the lease advisor checkpoint '
          'for high-stakes contracts.',
    ),
    const JourneyTaskDef(
      id: 's4-arrival-track',
      stageId: 'stage-4',
      title: 'Choose arrival track: solo vs family',
      whyItMatters: 'Family arrivals need school and childcare steps solo arrivals do not.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'arrival_track',
      setsTrackValue: 'solo',
    ),
    const JourneyTaskDef(
      id: 's4-digital-status',
      stageId: 'stage-4',
      title: 'Digital status and ID setup',
      whyItMatters: 'eVisa / share code mistakes block work and rent.',
      kind: JourneyTaskKind.submitText,
      excludedPathways: ['britishCitizen'],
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
    ),
    const JourneyTaskDef(
      id: 's4-healthcare',
      stageId: 'stage-4',
      title: 'Primary healthcare registration',
      whyItMatters: 'GP and insurance registration protect you in the first weeks.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's4-financial-rails',
      stageId: 'stage-4',
      title: 'Financial rails: bank account and tax ID',
      whyItMatters: 'Without a local account and tax ID, payroll and rent stall.',
      kind: JourneyTaskKind.submitText,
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
    ),
    const JourneyTaskDef(
      id: 's4-housing',
      stageId: 'stage-4',
      title: 'Scam-free housing and lease review',
      whyItMatters: 'AI can flag illegal clauses; advisors review high-stakes leases.',
      kind: JourneyTaskKind.submitFile,
    ),
    const JourneyTaskDef(
      id: 's4-family-school',
      stageId: 'stage-4',
      title: 'School placement and childcare accounts',
      whyItMatters: 'Family arrivals need council school steps early.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'arrival_track',
      trackId: 'family',
    ),
    const JourneyTaskDef(
      id: 's4-advisor-lease',
      stageId: 'stage-4',
      title: 'Advisor checkpoint: lease or job contract review',
      whyItMatters: 'Human review before you sign irreversible contracts.',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
  ];

  // —— Stage 5 (shared) ——
  static final _stage5 = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's5-learn-career',
      stageId: 'stage-5',
      title: 'Career acceleration briefing',
      whyItMatters: 'Local CV norms, tax codes, and visa-legal side income differ from home.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Localise your CV, complete license conversion where needed, build credit carefully, and fix emergency tax codes. Side hustles must stay within visa rules.',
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
          'Localise your CV for UK recruiters, complete any license conversion, '
          'build credit (electoral roll + on-time bills), and fix emergency tax '
          'codes. Self-employment is allowed — still keep clean records for HMRC.',
    ),
    const JourneyTaskDef(
      id: 's5-career-track',
      stageId: 'stage-5',
      title: 'Choose career track',
      whyItMatters: 'Corporate/clinical vs contracting change tax and visa constraints.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'career_track',
      setsTrackValue: 'corporate_clinical',
    ),
    const JourneyTaskDef(
      id: 's5-cv',
      stageId: 'stage-5',
      title: 'Local CV and LinkedIn localisation',
      whyItMatters: 'Home-country CVs often undersell experience in UK metrics.',
      kind: JourneyTaskKind.submitFile,
      badgeOnVerify: 'CV localised',
    ),
    const JourneyTaskDef(
      id: 's5-license',
      stageId: 'stage-5',
      title: 'License conversion and onboarding plan',
      whyItMatters: 'Trainee vs full salary hinges on completing conversion steps.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's5-credit',
      stageId: 'stage-5',
      title: 'Credit score engine checklist',
      whyItMatters: 'Electoral roll and rental reporting accelerate credit history.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's5-tax-code',
      stageId: 'stage-5',
      title: 'Workplace rights and tax code audit',
      whyItMatters: 'Emergency tax codes quietly cut take-home pay.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's5-side-hustle',
      stageId: 'stage-5',
      title: 'Visa-legal contracting / side-hustle plan',
      whyItMatters: 'Some visas restrict self-employment — check before you trade.',
      kind: JourneyTaskKind.submitText,
      trackKey: 'career_track',
      trackId: 'side_hustle',
      excludedPathways: ['britishCitizen'],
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
    ),
    const JourneyTaskDef(
      id: 's5-citizen-dual-tax',
      stageId: 'stage-5',
      pathwayScope: 'britishCitizen',
      title: 'Dual-country tax residency worksheet',
      whyItMatters:
          'Days in the UK vs abroad decide UK tax residency — capture a simple '
          'day-count before year-end surprises.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's5-advisor-tax',
      stageId: 'stage-5',
      title: 'Advisor checkpoint: tax structuring',
      whyItMatters:
          'Cross-border tax advice needs a human advisor. Book a session before restructuring income across corridors.',
      kind: JourneyTaskKind.advisorCheckpoint,
    ),
  ];

  // —— Stages 6–7 education-only (no remittance / invest / trade product) ——
  static final _stage6Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's6-remittance-edu',
      stageId: 'stage-6',
      title: 'Regulated remittance education',
      whyItMatters:
          'Sending money home safely starts with regulated corridors — not informal agents. gudgide does not run a remittance wallet yet.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Use FCA/CBN-regulated providers, compare total fees (FX + transfer), and keep receipts. Avoid black-market cash swaps that can freeze bank accounts. When a remittance product ships later, it will sit behind this education.',
      badgeOnVerify: 'Remittance aware',
    ),
    const JourneyTaskDef(
      id: 's6-family-sponsor',
      stageId: 'stage-6',
      title: 'Family sponsorship threshold worksheet',
      whyItMatters:
          'Sponsor income rules change. Capture your current salary and dependents so you know when reunification is realistic.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's6-ilr-tracker',
      stageId: 'stage-6',
      title: 'ILR / citizenship absence log',
      whyItMatters:
          'Exceeding absence limits can reset settlement clocks. Log trips outside the country now so you are not guessing later.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Settlement tracker started',
      excludedPathways: ['britishCitizen'],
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
    ),
    const JourneyTaskDef(
      id: 's6-learn-family',
      stageId: 'stage-6',
      title: 'Cross-border family briefing',
      whyItMatters:
          'Supporting parents at home and bringing a spouse use different money and visa rules — keep them separate in your plan.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Track: (1) monthly support you can sustain after UK bills, (2) sponsor thresholds for dependents, (3) absence days for ILR. Education only — book an advisor for personalised strategy.',
      excludedPathways: ['britishCitizen'],
    ),
    const JourneyTaskDef(
      id: 's6-citizen-learn-family',
      stageId: 'stage-6',
      pathwayScope: 'britishCitizen',
      title: 'Citizen cross-border family briefing',
      whyItMatters:
          'Supporting relatives abroad and sponsoring a partner use different '
          'money and Home Office rules — keep them separate.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Track: (1) monthly support you can sustain after UK bills, '
          '(2) Appendix FM / sponsor income thresholds, (3) evidence of '
          'genuine relationship and adequate accommodation. Education only — '
          'book an advisor for personalised strategy.',
    ),
  ];

  static final _stage7Education = <JourneyTaskDef>[
    const JourneyTaskDef(
      id: 's7-host-wealth',
      stageId: 'stage-7',
      title: 'Host-country wealth building education',
      whyItMatters:
          'ISAs, pensions, and first-home readiness beat high-fee products. No brokerage is sold inside gudgide.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Learn the difference between cash ISA, stocks & shares ISA, and workplace pension. Emergency fund first, then long-term wrappers. Verify any adviser is FCA-registered.',
      badgeOnVerify: 'Wealth basics',
    ),
    const JourneyTaskDef(
      id: 's7-home-invest',
      stageId: 'stage-7',
      title: 'Safe home-country investing education',
      whyItMatters:
          'Informal “build for me” deals with relatives are a top diaspora loss. Learn escrow and verified channels before sending capital.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Prefer regulated instruments (treasury bills, licensed funds) over cash to a cousin. If buying land/property, use escrow lawyers and titled documentation — never WhatsApp-only deals.',
    ),
    const JourneyTaskDef(
      id: 's7-trade',
      stageId: 'stage-7',
      title: 'Import / export awareness',
      whyItMatters:
          'Cross-border trade needs customs compliance. gudgide does not run a freight marketplace in this release.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Map HS codes, partner with licensed freight forwarders, and keep invoices. Visa rules may restrict trading activity — check your leave conditions before starting.',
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
          'invoices. Prefer regulated corridors over informal cash deals when '
          'moving goods between Nigeria and the UK.',
    ),
    const JourneyTaskDef(
      id: 's7-wealth-plan',
      stageId: 'stage-7',
      title: 'Personal wealth education plan',
      whyItMatters:
          'Write a one-page plan: emergency fund target, ISA/pension next step, and what you will not fund informally at home.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Wealth plan drafted',
    ),
    const JourneyTaskDef(
      id: 's7-citizen-wealth-plan',
      stageId: 'stage-7',
      pathwayScope: 'britishCitizen',
      title: 'Returning-citizen wealth education plan',
      whyItMatters:
          'Capture ISA/pension steps plus any Nigeria assets you will keep '
          'or exit — avoid informal “build for me” traps.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Citizen wealth plan drafted',
    ),
  ];
}
