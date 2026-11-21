/// Categories of Admin attention events that can also email team@gudgide.com.
///
/// Why: shared ops inbox prefs — missing keys mean ON so ship stays fully loud.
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

/// Resolve enabled map — every known category defaults to true.
Map<String, bool> opsEmailPrefsWithDefaults(Map<String, dynamic>? raw) {
  final out = <String, bool>{};
  for (final c in kOpsEmailAlertCategories) {
    final v = raw?[c.id];
    out[c.id] = v != false;
  }
  return out;
}
