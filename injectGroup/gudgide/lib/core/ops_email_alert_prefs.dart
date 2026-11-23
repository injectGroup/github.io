/// Categories of Admin attention events for ops email + staff Admin Alerts.
///
/// Why: super admin always receives every category (email + dashboard). Other
/// staff opt in per category on their profile (`users/{uid}.opsEmailAlerts`).
/// Missing staff keys mean OFF for both email and Alerts.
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

/// Map an Admin Alerts `type` (or stored `category`) to an ops-prefs id.
///
/// Why: staff Alerts filter uses the same keys as ops email toggles; super
/// admin ignores this and always sees every row.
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
  if (kind.contains('escalation') || kind.contains('hitl')) {
    return 'escalation';
  }
  return 'escalation';
}

/// Whether a staff member (not super admin) may see this Admin Alerts category.
bool staffMaySeeAdminNoticeCategory({
  required Map<String, bool> prefs,
  required String category,
}) =>
    prefs[category] == true;
