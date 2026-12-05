import 'package:gudgide/core/constants.dart';

/// One `#topic` members can tag, tied to the Journey stages and steps it
/// relates to.
///
/// Why: `#` is a suggestion only for now (nothing parses or indexes it), so
/// this table is the single source for which chips each member sees and for
/// the later step from a chat topic to the matching Journey task. Task ids are
/// checked against `JourneyCatalog` by `test/chat_topic_taxonomy_test.dart`.
class ChatTopic {
  const ChatTopic({
    required this.bucket,
    required this.tag,
    required this.stages,
    this.taskIds = const [],
    this.corridor,
  });

  /// Keyword-analytics bucket (`docs/design/keyword-analytics.md`).
  final String bucket;

  /// Lowercase, hyphenated, no spaces, dots or `@`: the contact-detail filter
  /// must never mistake a tag for an email address.
  final String tag;

  /// Journey stage numbers (1 to 7) this topic is most useful in.
  final List<int> stages;

  /// Catalogue task ids the topic maps to.
  final List<String> taskIds;

  /// `nigeria` or `uk` when the topic only applies to one corridor.
  final String? corridor;
}

const _allStages = [1, 2, 3, 4, 5, 6, 7];

const kChatTopicTaxonomy = <ChatTopic>[
  // —— Immigration & Legal ——
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'visa',
    stages: [1, 2, 3],
    taskIds: ['s3-learn-visa'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'atas',
    stages: [1],
    taskIds: ['s1-students-atas'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'criminal-record',
    stages: [1],
    taskIds: ['s1-workers-dbs'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'endorsement',
    stages: [1, 3],
    taskIds: ['s1-innovator-endorsement'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'cos',
    stages: [3],
    taskIds: ['s3-workers-cos'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'cas',
    stages: [3],
    taskIds: ['s3-students-cas'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'tb-test',
    stages: [3],
    taskIds: ['s3-tb-test'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'biometrics',
    stages: [3],
    taskIds: ['s3-ng-visa-appointment'],
    corridor: 'nigeria',
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'evisa',
    stages: [4],
    taskIds: ['s4-digital-status'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'share-code',
    stages: [4, 5],
    taskIds: ['s4-digital-status'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'ilr',
    stages: [6],
    taskIds: ['s6-ilr-tracker'],
  ),
  ChatTopic(
    bucket: 'Immigration & Legal',
    tag: 'citizenship',
    stages: [6, 7],
    taskIds: ['s6-ilr-tracker'],
  ),

  // —— Housing & Accommodation ——
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'housing',
    stages: [2, 3, 4, 5],
    taskIds: [
      's3-students-housing-search',
      's3-workers-housing-search',
      's3-housing-search',
      's3-scam-housing',
      's3-housing-lease',
      's4-housing',
      's2-citizen-tax-housing',
    ],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'lease-review',
    stages: [3],
    taskIds: ['s3-housing-lease'],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'tenancy-rights',
    stages: [4],
    taskIds: ['s4-tenancy-rights'],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'deposit',
    stages: [3, 4],
    // Why: Stage 3 owns know-before-you-pay deposit protection; Stage 4 only
    // confirms scheme details after money moved.
    taskIds: [
      's3-deposit-protection',
      's3-scam-housing',
      's3-housing-lease',
      's4-tenancy-rights',
    ],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'flatshare',
    stages: [3, 4],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'council-tax',
    stages: [4],
    taskIds: ['s4-council-tax'],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'utilities',
    stages: [4],
    taskIds: ['s4-utilities'],
  ),
  ChatTopic(
    bucket: 'Housing & Accommodation',
    tag: 'tv-licence',
    stages: [4],
    taskIds: ['s4-tv-licence'],
  ),

  // —— Banking & Finance ——
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'budget',
    stages: [2],
    taskIds: ['s2-budget-calculator'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'funding',
    stages: [2],
    taskIds: ['s2-learn-funding'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'scholarships',
    stages: [1, 2],
    taskIds: ['s2-sponsorship-grants'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'proof-of-funds',
    stages: [2, 3],
    taskIds: ['s2-students-pof', 's2-students-maintenance-period'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'translations',
    stages: [2, 3],
    taskIds: ['s2-translations'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'bank-account',
    stages: [2, 4],
    taskIds: ['s4-financial-rails', 's2-citizen-credit-transfer'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'credit-score',
    stages: [5],
    taskIds: ['s5-credit'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'tax-code',
    stages: [5],
    taskIds: ['s5-tax-code'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'payslip',
    stages: [5],
    taskIds: ['s5-payslip'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'pension',
    stages: [5],
    taskIds: ['s5-pension'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'self-assessment',
    stages: [5],
    taskIds: ['s5-self-assessment'],
  ),
  ChatTopic(
    bucket: 'Banking & Finance',
    tag: 'remittance',
    stages: [6],
    taskIds: ['s6-remittance-edu', 's6-remittance-comparison'],
  ),

  // —— Employment & Career ——
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'sponsorship-profile',
    stages: [1],
    taskIds: ['s1-sponsorship-edge-profile'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'salary-threshold',
    stages: [2],
    taskIds: ['s2-workers-salary-threshold'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'english-test',
    stages: [2],
    taskIds: ['s2-workers-english'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'cv',
    stages: [5],
    taskIds: ['s5-cv'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'licence-conversion',
    stages: [5],
    taskIds: ['s5-license'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'side-hustle',
    stages: [5],
    taskIds: ['s5-side-hustle'],
  ),
  ChatTopic(
    bucket: 'Employment & Career',
    tag: 'workplace-rights',
    stages: [5],
    taskIds: ['s5-tax-code'],
  ),

  // —— Healthcare & Wellbeing ——
  ChatTopic(
    bucket: 'Healthcare & Wellbeing',
    tag: 'gp',
    stages: [4],
    taskIds: ['s4-healthcare'],
  ),
  ChatTopic(
    bucket: 'Healthcare & Wellbeing',
    tag: 'dentist',
    stages: [4],
    taskIds: ['s4-dentist'],
  ),
  ChatTopic(
    bucket: 'Healthcare & Wellbeing',
    tag: 'mental-health',
    stages: _allStages,
    taskIds: ['s4-healthcare'],
  ),
  ChatTopic(
    bucket: 'Healthcare & Wellbeing',
    tag: 'homesickness',
    stages: [4, 5],
  ),

  // —— Family & Education ——
  ChatTopic(
    bucket: 'Family & Education',
    tag: 'school',
    stages: [4, 6],
    taskIds: ['s4-family-school', 's6-school-transition'],
  ),
  ChatTopic(
    bucket: 'Family & Education',
    tag: 'child-benefit',
    stages: [6],
    taskIds: ['s6-child-benefit'],
  ),
  ChatTopic(
    bucket: 'Family & Education',
    tag: 'sponsoring-family',
    stages: [6],
    taskIds: ['s6-family-sponsor'],
  ),
  ChatTopic(
    bucket: 'Family & Education',
    tag: 'university-applications',
    stages: [1],
    taskIds: ['s1-students-school-apply'],
  ),

  // —— Service requests ——
  ChatTopic(
    bucket: 'Service requests',
    tag: 'shipping',
    stages: [2, 3],
    taskIds: ['s2-citizen-shipping', 's3-citizen-travel-pack'],
  ),
  ChatTopic(
    bucket: 'Service requests',
    tag: 'mobile-phone',
    stages: [4],
    taskIds: ['s4-mobile-phone'],
  ),
  ChatTopic(
    bucket: 'Service requests',
    tag: 'driving-licence',
    stages: [4],
    taskIds: ['s4-driving-licence'],
  ),
  ChatTopic(
    bucket: 'Service requests',
    tag: 'nin-passport',
    stages: [1],
    taskIds: ['s1-ng-nin-passport-link'],
    corridor: 'nigeria',
  ),
  ChatTopic(
    bucket: 'Service requests',
    tag: 'certificates',
    stages: [1],
    taskIds: ['s1-ng-certificates'],
    corridor: 'nigeria',
  ),

  // —— Lifecycle transitions ——
  ChatTopic(
    bucket: 'Lifecycle transitions',
    tag: 'wealth',
    stages: [6, 7],
    taskIds: ['s7-wealth-plan'],
  ),
  ChatTopic(
    bucket: 'Lifecycle transitions',
    tag: 'investing',
    stages: [7],
    taskIds: ['s7-home-invest'],
  ),
  ChatTopic(
    bucket: 'Lifecycle transitions',
    tag: 'buying-property',
    stages: [6, 7],
    taskIds: ['s7-host-wealth'],
  ),
  ChatTopic(
    bucket: 'Lifecycle transitions',
    tag: 'business',
    stages: [5, 7],
    taskIds: ['s7-trade'],
  ),

  // —— Fraud, Scams & Safety ——
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'visa-scam',
    stages: [1, 3],
    taskIds: ['s1-scam-visa-fraud', 's3-scam-documents'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'housing-scam',
    stages: [3, 4],
    taskIds: ['s3-scam-housing', 's4-scam-housing-job'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'job-scam',
    stages: [1, 4, 5],
    taskIds: ['s4-scam-housing-job'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'money-scam',
    stages: [4, 6],
    taskIds: ['s4-scam-remittance'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'investment-scam',
    stages: [6, 7],
    taskIds: ['s6-scam-investment'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'data-protection',
    stages: _allStages,
    taskIds: ['s1-data-protection'],
  ),
  ChatTopic(
    bucket: 'Fraud, Scams & Safety',
    tag: 'community-safety',
    stages: _allStages,
    taskIds: ['s4-learn-arrival'],
  ),

  // —— Journey phases (the three rooms) ——
  ChatTopic(bucket: 'Journey phases', tag: 'launchpad', stages: [1, 2, 3]),
  ChatTopic(bucket: 'Journey phases', tag: 'arrival', stages: [4, 5]),
  ChatTopic(bucket: 'Journey phases', tag: 'diaspora-wealth', stages: [6, 7]),
];

/// Bucket of the three room tags (`#launchpad` and so on): rooms, not subjects.
const kJourneyPhasesBucket = 'Journey phases';

/// Topics the AI researches for staff (every tag except the room tags).
/// Mirrors `functions/lib/topicResearch.js`.
final researchTopics = <ChatTopic>[
  for (final t in kChatTopicTaxonomy)
    if (t.bucket != kJourneyPhasesBucket) t,
];

bool _appliesTo(ChatTopic topic, Corridor? corridor) =>
    topic.corridor == null ||
    corridor == null ||
    topic.corridor == corridor.name;

/// Tags for `#`, best first: topics for [stage], then every other topic that
/// fits [corridor]. Why the long tail: typing narrows the list, so a member in
/// stage 4 can still find `#visa`.
List<String> rankedTopicTags(int stage, {Corridor? corridor}) {
  final applicable = [
    for (final t in kChatTopicTaxonomy)
      if (_appliesTo(t, corridor)) t,
  ];
  return [
    for (final t in applicable)
      if (t.stages.contains(stage)) t.tag,
    for (final t in applicable)
      if (!t.stages.contains(stage)) t.tag,
  ];
}
