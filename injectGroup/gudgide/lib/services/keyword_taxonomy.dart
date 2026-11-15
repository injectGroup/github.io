/// Layer A keyword taxonomy for admin analytics.
///
/// Mirrors the design pack in `docs/design/keyword-analytics.md`.
/// Layer B (embeddings / LLM) should remap hits onto the same [subCategory] ids.
enum KeywordBucket {
  problem,
  opportunity,
  safety,
  health,
  sentiment,
  culture,
}

extension KeywordBucketLabel on KeywordBucket {
  String get label => switch (this) {
        KeywordBucket.problem => 'Problem Statements',
        KeywordBucket.opportunity => 'Product Opportunities',
        KeywordBucket.safety => 'Fraud & Safety',
        KeywordBucket.health => 'Community Health',
        KeywordBucket.sentiment => 'Sentiment & AI',
        KeywordBucket.culture => 'Cultural Signals',
      };
}

class KeywordSubCategory {
  const KeywordSubCategory({
    required this.id,
    required this.bucket,
    required this.label,
    required this.phrases,
    this.buildSolutionEligible = false,
    this.immediateAlert = false,
  });

  final String id;
  final KeywordBucket bucket;
  final String label;
  final List<String> phrases;
  final bool buildSolutionEligible;
  final bool immediateAlert;
}

class KeywordHit {
  const KeywordHit({
    required this.subCategoryId,
    required this.bucket,
    required this.matchedPhrase,
  });

  final String subCategoryId;
  final KeywordBucket bucket;
  final String matchedPhrase;
}

/// Phrase lists + matcher (client-side Layer A). Keep in sync with Functions later.
abstract final class KeywordTaxonomy {
  static const buildSolutionThreshold = 20;
  static const rollingWindowDays = 30;

  static final List<KeywordSubCategory> all = [
    // Bucket 1 — Problem Statements
    KeywordSubCategory(
      id: 'problem.immigration',
      bucket: KeywordBucket.problem,
      label: 'Immigration & Legal',
      buildSolutionEligible: true,
      phrases: [
        'visa delay',
        'biometric appointment',
        'brp',
        'residency renewal',
        'sponsorship',
        'deportation',
        'immigration lawyer',
        'appeal',
      ],
    ),
    KeywordSubCategory(
      id: 'problem.housing',
      bucket: KeywordBucket.problem,
      label: 'Housing & Accommodation',
      buildSolutionEligible: true,
      phrases: [
        'landlord',
        'deposit',
        'guarantor',
        'flatshare',
        'eviction',
        'lease',
        'utility bills',
        'council tax',
        'tenant rights',
      ],
    ),
    KeywordSubCategory(
      id: 'problem.banking',
      bucket: KeywordBucket.problem,
      label: 'Banking & Finance',
      buildSolutionEligible: true,
      phrases: [
        'open bank account',
        'credit score',
        'remittance',
        'transfer fees',
        'tax return',
        'proof of address',
        'nin',
        'ssn',
      ],
    ),
    KeywordSubCategory(
      id: 'problem.employment',
      bucket: KeywordBucket.problem,
      label: 'Employment & Career',
      buildSolutionEligible: true,
      phrases: [
        'cv format',
        'credential recognition',
        'degree equivalence',
        'job offer',
        'sponsorship license',
        'interview',
        'minimum wage',
      ],
    ),
    KeywordSubCategory(
      id: 'problem.healthcare',
      bucket: KeywordBucket.problem,
      label: 'Healthcare & Wellbeing',
      buildSolutionEligible: true,
      phrases: [
        'register gp',
        'health insurance',
        'dentist',
        'prescription',
        'mental health',
        'homesick',
        'depression',
        'emergency',
      ],
    ),
    KeywordSubCategory(
      id: 'problem.family',
      bucket: KeywordBucket.problem,
      label: 'Family & Education',
      buildSolutionEligible: true,
      phrases: [
        'school admission',
        'childcare',
        'nursery',
        'spouse visa',
        'dependent',
        'bringing parents',
        'international school',
      ],
    ),
    // Bucket 2 — Opportunities
    KeywordSubCategory(
      id: 'opportunity.feature',
      bucket: KeywordBucket.opportunity,
      label: 'Feature Requests',
      phrases: [
        'wish the app had',
        'can you add',
        'feature request',
        'would be nice if',
        "ai couldn't answer",
        'bot failed',
      ],
    ),
    KeywordSubCategory(
      id: 'opportunity.service_gap',
      bucket: KeywordBucket.opportunity,
      label: 'Service & Partner Gaps',
      phrases: [
        'anyone know a good',
        'looking for a translator',
        'need shipping',
        'cargo',
        'notary',
        'immigration lawyer',
        'tax accountant',
      ],
    ),
    KeywordSubCategory(
      id: 'opportunity.lifecycle',
      bucket: KeywordBucket.opportunity,
      label: 'Lifecycle Transitions',
      phrases: [
        'buying a house',
        'mortgage',
        'starting a business',
        'citizenship test',
        'naturalization',
        'investing back home',
      ],
    ),
    // Bucket 3 — Safety
    KeywordSubCategory(
      id: 'safety.scam_finance',
      bucket: KeywordBucket.safety,
      label: 'Financial & Remittance Scams',
      immediateAlert: true,
      phrases: [
        'black market rate',
        'send via zelle',
        'cashapp',
        'crypto investment',
        'double your money',
        'urgent loan',
        'western union',
      ],
    ),
    KeywordSubCategory(
      id: 'safety.scam_immigration',
      bucket: KeywordBucket.safety,
      label: 'Immigration & Document Fraud',
      immediateAlert: true,
      phrases: [
        'fake documents',
        'buy visa',
        'guaranteed job letter',
        'under the table',
        'bypass',
        'agent who knows someone',
      ],
    ),
    KeywordSubCategory(
      id: 'safety.scam_housing_job',
      bucket: KeywordBucket.safety,
      label: 'Housing & Job Scams',
      immediateAlert: true,
      phrases: [
        'pay deposit before viewing',
        'western union landlord',
        'data entry work from home',
        'passport scan upfront',
      ],
    ),
    // Bucket 4 — Health
    KeywordSubCategory(
      id: 'health.harassment',
      bucket: KeywordBucket.health,
      label: 'Harassment & Discrimination',
      immediateAlert: true,
      phrases: [
        'tribalism',
        'xenophobia',
        'go back to',
        'shut up',
        'idiot',
      ],
    ),
    KeywordSubCategory(
      id: 'health.spam',
      bucket: KeywordBucket.health,
      label: 'Spam & Unauthorized Promo',
      immediateAlert: true,
      phrases: [
        'join my whatsapp group',
        'dm me for rates',
        'link in bio',
        'promo code',
        'buy my course',
      ],
    ),
    KeywordSubCategory(
      id: 'health.pii',
      bucket: KeywordBucket.health,
      label: 'Personal details leaked',
      immediateAlert: true,
      phrases: [
        'passport number',
        'my nin is',
        'iban',
        'sort code',
      ],
    ),
    // Bucket 5 — Sentiment
    KeywordSubCategory(
      id: 'sentiment.praise',
      bucket: KeywordBucket.sentiment,
      label: 'AI Praise & Wins',
      phrases: [
        'thanks to the ai',
        'got my visa',
        'landed the job',
        'finally settled',
        'this platform saved me',
        'worked!',
      ],
    ),
    KeywordSubCategory(
      id: 'sentiment.ai_fail',
      bucket: KeywordBucket.sentiment,
      label: 'AI Frustration',
      phrases: [
        'bot is wrong',
        'outdated info',
        "doesn't understand",
        'useless answer',
        'talk to a human',
        'admin help',
      ],
    ),
    KeywordSubCategory(
      id: 'sentiment.churn',
      bucket: KeywordBucket.sentiment,
      label: 'Churn & Dissatisfaction',
      phrases: [
        'leaving this app',
        'waste of time',
        'too expensive',
        'cancelling',
        'dead group',
        'nobody replies',
      ],
    ),
    // Bucket 6 — Culture
    KeywordSubCategory(
      id: 'culture.events',
      bucket: KeywordBucket.culture,
      label: 'Events & Meetups',
      phrases: [
        'meetup',
        'diaspora event',
        'independence day',
        'holiday dinner',
        'networking night',
        'football watch',
      ],
    ),
    KeywordSubCategory(
      id: 'culture.food',
      bucket: KeywordBucket.culture,
      label: 'Food & Cultural Goods',
      phrases: [
        'african store',
        'asian store',
        'latin store',
        'halal',
        'kosher',
        'spices',
        'shipping from home',
      ],
    ),
  ];

  static KeywordSubCategory? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  static List<KeywordSubCategory> get problemCategories =>
      all.where((s) => s.bucket == KeywordBucket.problem).toList();

  /// Returns all Layer A hits for [text] (may be empty).
  static List<KeywordHit> match(String text) {
    final lower = text.toLowerCase();
    if (lower.trim().isEmpty) return const [];
    final hits = <KeywordHit>[];
    for (final sub in all) {
      for (final phrase in sub.phrases) {
        if (lower.contains(phrase.toLowerCase())) {
          hits.add(
            KeywordHit(
              subCategoryId: sub.id,
              bucket: sub.bucket,
              matchedPhrase: phrase,
            ),
          );
          break; // one hit per subcategory per message
        }
      }
    }
    return hits;
  }

  static String clusterIdFor({
    required String subCategoryId,
    required String matchedPhrase,
  }) {
    final key = matchedPhrase
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return '$subCategoryId:$key';
  }
}
