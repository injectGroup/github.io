/// Categories of Admin attention events for ops email + Admin Alerts.
///
/// Why: every admin (super or staff) opts in per category on Staff settings
/// (`users/{uid}.opsEmailAlerts`). Missing keys mean OFF for staff. Super
/// admin with **no saved prefs map** is treated as all-on for Alerts (legacy
/// always-on behaviour) until they save toggles; email routing uses the same
/// seed so unlocking toggles does not mute overnight.
class OpsEmailAlertCategory {
  const OpsEmailAlertCategory({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

/// Stable ids — must match Functions `opsEmailAlerts.js` category keys.
const kOpsEmailAlertCategories = <OpsEmailAlertCategory>[
  OpsEmailAlertCategory(
    id: 'escalation',
    title: 'HITL escalations',
    subtitle: 'Human handoff, distress, and personal-advice tickets',
  ),
  OpsEmailAlertCategory(
    id: 'moderation',
    title: 'Moderation strikes',
    subtitle: 'Strike 2 final warnings and strike 3 bans',
  ),
  OpsEmailAlertCategory(
    id: 'reports',
    title: 'Member & AI reports',
    subtitle: 'Chat message reports and AI reply reports',
  ),
  OpsEmailAlertCategory(
    id: 'feedback',
    title: 'Feedback & email operators',
    subtitle: 'In-app feedback and “email operators” submissions',
  ),
  OpsEmailAlertCategory(
    id: 'knowledge',
    title: 'Knowledge reviews',
    subtitle: 'Corpus / guidance page changes waiting for staff approval',
  ),
  OpsEmailAlertCategory(
    id: 'payment',
    title: 'Payment ops reports',
    subtitle: 'Checkout and plan payment events',
  ),
  OpsEmailAlertCategory(
    id: 'signup',
    title: 'Signup & OTP ops reports',
    subtitle: 'Registration codes sent and new verified signups',
  ),
  OpsEmailAlertCategory(
    id: 'deletion',
    title: 'Account deletion ops reports',
    subtitle: 'When a member schedules account deletion',
  ),
];

/// Staff opt-in map — every known category defaults to **false** (explicit on).
Map<String, bool> opsEmailPrefsWithDefaults(Map<String, dynamic>? raw) {
  final out = <String, bool>{};
  for (final c in kOpsEmailAlertCategories) {
    final v = raw?[c.id];
    out[c.id] = v == true;
  }
  return out;
}

/// True when the user has ever saved an `opsEmailAlerts` map (non-empty).
bool hasSavedOpsEmailPrefs(Map<String, dynamic>? userData) {
  final raw = userData?['opsEmailAlerts'];
  return raw is Map && raw.isNotEmpty;
}

/// All categories enabled — used for super-admin missing-prefs fallback/seed.
Map<String, bool> opsEmailPrefsAllOn() => {
      for (final c in kOpsEmailAlertCategories) c.id: true,
    };

/// Map an Admin Alerts `type` (or stored `category`) to an ops-prefs id.
///
/// Why: Alerts filter uses the same keys as ops email toggles. Super admin
/// with no saved prefs map skips the filter (all-on); once prefs exist, the
/// same `staffMaySeeAdminNoticeCategory` gate applies.
String adminNoticeCategoryForType(String typeOrCategory) {
  final kind = typeOrCategory.trim().toLowerCase();
  if (kind.isEmpty) return 'escalation';
  for (final c in kOpsEmailAlertCategories) {
    if (c.id == kind) return c.id;
  }
  if (kind == 'otp-sent' ||
      kind == 'otp_sent' ||
      kind == 'signup' ||
      kind.contains('signup') ||
      kind.contains('register') ||
      kind.contains('otp')) {
    return 'signup';
  }
  if (kind == 'subscription' ||
      kind.contains('payment') ||
      kind.contains('subscription')) {
    return 'payment';
  }
  if (kind.contains('feedback') || kind.contains('email_operators')) {
    return 'feedback';
  }
  if (kind.contains('moderation') || kind.contains('flag') || kind.contains('strike')) {
    return 'moderation';
  }
  if (kind.contains('report') || kind.contains('ai_reply')) {
    return 'reports';
  }
  if (kind.contains('knowledge') ||
      kind.contains('corpus') ||
      kind.contains('partner_price') ||
      kind.contains('build_solution')) {
    return 'knowledge';
  }
  if (kind.contains('deletion') || kind.contains('rights')) {
    return 'deletion';
  }
  if (kind.contains('escalation') ||
      kind.contains('hitl') ||
      kind.contains('private_ai')) {
    return 'escalation';
  }
  return 'escalation';
}

/// Whether this ops-prefs map allows the Admin Alerts category (explicit true).
bool staffMaySeeAdminNoticeCategory({
  required Map<String, bool> prefs,
  required String category,
}) =>
    prefs[category] == true;
