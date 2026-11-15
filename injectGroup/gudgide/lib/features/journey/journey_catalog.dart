import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Static Journey curriculum: all pathways × stages 1–7 (stubs for scaffold).
class JourneyCatalog {
  JourneyCatalog._();

  static const stages = <JourneyStageDef>[
    JourneyStageDef(
      id: 'stage-1',
      number: 1,
      title: 'Diagnostic and route clarity',
      summary: 'Confirm eligibility, route, and the right track for your pathway.',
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
      title: 'Journey briefing: how stages and tasks work',
      whyItMatters:
          'You advance by completing real tasks — learning, submitting proof, and AI verification — not by ticking boxes.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'Each Journey stage contains tasks. Learn tasks unlock context. Submit tasks need text or files in your Relocation vault. Advisor checkpoints book a human review before high-stakes steps. Stages 6–7 are Coming soon.',
      badgeOnVerify: 'Journey started',
    ),
    // Workers
    const JourneyTaskDef(
      id: 's1-workers-credential-audit',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Credential and salary threshold audit',
      whyItMatters:
          'Confirms whether your qualifications and expected salary meet the skilled worker route before you spend on exams or recruiters.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-workers-track-choice',
      stageId: 'stage-1',
      pathwayScope: 'workers',
      title: 'Choose route track: sponsorship vs exam-first',
      whyItMatters:
          'Direct sponsorship and exam-first paths need different budgets and timelines.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'route_track',
      setsTrackValue: 'exam_first',
    ),
    // Students
    const JourneyTaskDef(
      id: 's1-students-roi',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Course ROI and Graduate Route audit',
      whyItMatters:
          'Links course choice to post-study work options so tuition spend matches your goals.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-students-track',
      stageId: 'stage-1',
      pathwayScope: 'students',
      title: 'Choose study track: high-demand career vs research',
      whyItMatters: 'STEM / high-demand vs research paths change funding and visa strategy.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'study_track',
      setsTrackValue: 'high_demand',
    ),
    // Asylum
    const JourneyTaskDef(
      id: 's1-asylum-eligibility',
      stageId: 'stage-1',
      pathwayScope: 'asylum',
      title: 'Legal eligibility and safe corridor assessment',
      whyItMatters:
          'Documents the corridor you are using and flags when you need pro-bono legal support.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-asylum-track',
      stageId: 'stage-1',
      pathwayScope: 'asylum',
      title: 'Choose claim track',
      whyItMatters: 'In-country, resettlement, and humanitarian visas use different evidence packs.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'claim_track',
      setsTrackValue: 'in_country',
    ),
    // Family
    const JourneyTaskDef(
      id: 's1-family-threshold',
      stageId: 'stage-1',
      pathwayScope: 'family',
      title: 'Relationship and sponsor income threshold check',
      whyItMatters: 'Avoids filing when the sponsor income or relationship evidence is incomplete.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-family-track',
      stageId: 'stage-1',
      pathwayScope: 'family',
      title: 'Choose dependent track',
      whyItMatters: 'Spouse, child, and adult dependent relative routes have different proof sets.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'dependent_track',
      setsTrackValue: 'spouse',
    ),
    // Innovator
    const JourneyTaskDef(
      id: 's1-innovator-endorsement',
      stageId: 'stage-1',
      pathwayScope: 'innovator',
      title: 'Endorsement body fit audit',
      whyItMatters: 'Matches your profile to the right endorsing body before building the pack.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-innovator-track',
      stageId: 'stage-1',
      pathwayScope: 'innovator',
      title: 'Choose talent track',
      whyItMatters: 'Exceptional talent vs Innovator Founder change evidence and ILR timelines.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'talent_track',
      setsTrackValue: 'innovator_founder',
    ),
    // Ancestry / YMS
    const JourneyTaskDef(
      id: 's1-ancestry-lineage',
      stageId: 'stage-1',
      pathwayScope: 'ancestryYms',
      title: 'Birth / lineage audit or YMS ballot tracker',
      whyItMatters: 'Confirms documentary chain or ballot status before paying fees.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-ancestry-track',
      stageId: 'stage-1',
      pathwayScope: 'ancestryYms',
      title: 'Choose mobility track',
      whyItMatters: '2-year Youth Mobility vs Ancestry-to-settlement need different planning.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'mobility_track',
      setsTrackValue: 'ancestry_settlement',
    ),
    // British citizen / repatriation
    const JourneyTaskDef(
      id: 's1-citizen-british-passport',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Check British passport validity (or Certificate of Entitlement)',
      whyItMatters:
          'From February 2026, British dual nationals must travel on a valid '
          'British passport (or Certificate of Entitlement) — a Nigerian '
          'passport alone is not enough to board for the UK.',
      kind: JourneyTaskKind.learn,
      learnBody:
          'If you hold British citizenship and another nationality, plan travel '
          'on your British passport. Check expiry covers your whole trip plus '
          'buffer. If the passport is expired or you have never held one, start '
          'renewal or a Certificate of Entitlement before booking flights. '
          'Do not rely on visa-route checklists — you already have Right of Abode.',
      badgeOnVerify: 'British travel docs checked',
    ),
    const JourneyTaskDef(
      id: 's1-citizen-relocation-priorities',
      stageId: 'stage-1',
      pathwayScope: 'britishCitizen',
      title: 'Choose citizen relocation focus',
      whyItMatters:
          'Citizens skip immigration filings — priorities are housing, tax '
          'residency, shipping, and credit/finance setup.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'citizen_track',
      setsTrackValue: 'first_move',
    ),
    // Temporary religious
    const JourneyTaskDef(
      id: 's1-religious-role',
      stageId: 'stage-1',
      pathwayScope: 'temporaryReligious',
      title: 'Role and sponsor certificate check',
      whyItMatters: 'Confirms the religious worker / temporary role fits the visa category.',
      kind: JourneyTaskKind.submitText,
    ),
    // Visitors
    const JourneyTaskDef(
      id: 's1-visitors-purpose',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Purpose of visit and ties-to-home score',
      whyItMatters:
          'Visitor routes need a clear purpose and strong ties home — overstaying is never advised.',
      kind: JourneyTaskKind.submitText,
    ),
    const JourneyTaskDef(
      id: 's1-visitors-track',
      stageId: 'stage-1',
      pathwayScope: 'visitors',
      title: 'Choose visit track',
      whyItMatters: 'Tourism, business, and medical visits need different evidence.',
      kind: JourneyTaskKind.calculator,
      setsTrackKey: 'visit_track',
      setsTrackValue: 'tourism',
    ),
    // Other
    const JourneyTaskDef(
      id: 's1-other-diagnostic',
      stageId: 'stage-1',
      pathwayScope: 'other',
      title: 'Open diagnostic: clarify your pathway',
      whyItMatters: 'If you are unsure, capture facts so we can point you to a named pathway.',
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
    ),
    const JourneyTaskDef(
      id: 's3-landing-plan',
      stageId: 'stage-3',
      title: 'Flight, TB test, and 90-day landing cash plan',
      whyItMatters: 'Arrival week fails when cash, TB, or flights are left late.',
      kind: JourneyTaskKind.submitText,
      badgeOnVerify: 'Pre-departure ready',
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
  ];
}
