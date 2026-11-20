/// Partner pipeline labels and which moves the admin offers.
///
/// Why a mirror: the server (`functions/lib/partnerStatus.js`) is the only
/// authority and rejects anything not allowed. This copy just decides which
/// buttons to show, so keep the two in step when the pipeline changes.
class PartnerPipeline {
  const PartnerPipeline._();

  static const statuses = <String>[
    'prospect',
    'contacted',
    'negotiating',
    'agreed',
    'integrating',
    'active',
    'paused',
    'declined',
    'ended',
  ];

  static const _transitions = <String, List<String>>{
    'prospect': ['contacted', 'declined'],
    'contacted': ['negotiating', 'declined'],
    'negotiating': ['agreed', 'declined'],
    'agreed': ['integrating', 'active', 'declined'],
    'integrating': ['agreed', 'active', 'declined'],
    'active': ['paused', 'ended'],
    'paused': ['active', 'ended'],
    'declined': ['prospect'],
    'ended': [],
  };

  /// Moves that change what members see or what the AI may cite.
  static const superAdminOnly = <String>{'active', 'paused', 'ended'};

  static const statusLabels = <String, String>{
    'prospect': 'Prospect',
    'contacted': 'Contacted',
    'negotiating': 'Negotiating',
    'agreed': 'Agreed',
    'integrating': 'Integrating',
    'active': 'Active',
    'paused': 'Paused',
    'declined': 'Declined',
    'ended': 'Ended',
  };

  static const categoryLabels = <String, String>{
    'immigration_adviser': 'Immigration adviser',
    'legal': 'Legal',
    'migrant_support': 'Migrant support',
    'community_hub': 'Community hub',
    'government': 'Government',
    'education': 'Education',
    'travel': 'Travel',
    'banking': 'Banking',
    'tech': 'Tech',
    'other': 'Other',
  };

  static const relationshipLabels = <String, String>{
    'partner': 'Partner',
    'listed_resource': 'Listed resource',
    'competitor': 'Competitor',
    'context': 'Context only',
  };

  static const corridorLabels = <String, String>{
    'UK': 'UK',
    'NG': 'Nigeria',
    'BOTH': 'UK and Nigeria',
  };

  static const agreementLabels = <String, String>{
    'none': 'None yet',
    'mou': 'MoU',
    'referral': 'Referral agreement',
    'api_sla': 'API / SLA',
    'listing': 'Directory listing',
  };

  static const integrationModeLabels = <String, String>{
    'none': 'None',
    'manual': 'Manual updates',
    'webhook': 'Webhook (partner pushes)',
    'api': 'API (we check)',
  };

  static const linkKindLabels = <String, String>{
    'website': 'Website',
    'api_docs': 'API docs',
    'contract': 'Contract',
    'crm': 'CRM',
    'social': 'Social',
    'other': 'Other',
  };

  static String label(Map<String, String> labels, String? key) =>
      labels[key] ?? (key == null || key.isEmpty ? 'Not set' : key);

  /// Statuses the admin may offer from [from], given the signed-in role.
  /// Super-admin-only moves are hidden (not disabled) for staff.
  static List<String> nextStatuses(String from, {required bool isSuperAdmin}) {
    return [
      for (final to in _transitions[from] ?? const <String>[])
        if (isSuperAdmin || !superAdminOnly.contains(to)) to,
    ];
  }

  /// Relationships that can ever go live; others are kept for reference only.
  static bool canGoLive(String? relationship) =>
      relationship == 'partner' || relationship == 'listed_resource';

  /// Early-stage partners that may be sent a partnership request.
  static bool canSendRequest(String status, String? relationship) =>
      const {'prospect', 'contacted', 'negotiating'}.contains(status) &&
      canGoLive(relationship);
}
