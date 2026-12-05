/// Member-declared purpose for custom Documents vault uploads ("Add other").
///
/// Why: segment tags place the file; purpose tells the system and AI *what it is
/// for* when the checklist slot is a free-labelled custom paper.
library;

/// Stable purpose ids persisted on `workspaceDocuments.memberPurpose`.
enum WorkspaceDocMemberPurpose {
  applicationEvidence,
  housingInventory,
  identityStatus,
  study,
  work,
  travelPrep,
  other,
}

extension WorkspaceDocMemberPurposeX on WorkspaceDocMemberPurpose {
  String get id => switch (this) {
        WorkspaceDocMemberPurpose.applicationEvidence => 'application_evidence',
        WorkspaceDocMemberPurpose.housingInventory => 'housing_inventory',
        WorkspaceDocMemberPurpose.identityStatus => 'identity_status',
        WorkspaceDocMemberPurpose.study => 'study',
        WorkspaceDocMemberPurpose.work => 'work',
        WorkspaceDocMemberPurpose.travelPrep => 'travel_prep',
        WorkspaceDocMemberPurpose.other => 'other',
      };

  String get label => switch (this) {
        WorkspaceDocMemberPurpose.applicationEvidence =>
          'Application / visa evidence',
        WorkspaceDocMemberPurpose.housingInventory =>
          'Housing / inventory / meters',
        WorkspaceDocMemberPurpose.identityStatus => 'Identity / status paper',
        WorkspaceDocMemberPurpose.study => 'Study / school',
        WorkspaceDocMemberPurpose.work => 'Work / job',
        WorkspaceDocMemberPurpose.travelPrep => 'Travel prep',
        WorkspaceDocMemberPurpose.other => 'Other',
      };

  String get hint => switch (this) {
        WorkspaceDocMemberPurpose.applicationEvidence =>
          'Proof you will attach to an application or appointment pack',
        WorkspaceDocMemberPurpose.housingInventory =>
          'Condition photos/video, meters, keys, move-in evidence',
        WorkspaceDocMemberPurpose.identityStatus =>
          'ID, status letter, or similar identity paperwork',
        WorkspaceDocMemberPurpose.study =>
          'CAS, offer, transcripts, school letters',
        WorkspaceDocMemberPurpose.work =>
          'CoS, job offer, payslips, employer letters',
        WorkspaceDocMemberPurpose.travelPrep =>
          'Tickets, itinerary, hotel, travel insurance',
        WorkspaceDocMemberPurpose.other =>
          'Something else — say what it is for below',
      };
}

WorkspaceDocMemberPurpose? parseWorkspaceDocMemberPurpose(String? raw) {
  final id = (raw ?? '').trim().toLowerCase();
  if (id.isEmpty) return null;
  for (final p in WorkspaceDocMemberPurpose.values) {
    if (p.id == id) return p;
  }
  return null;
}

/// Max decoded byte length accepted for vault uploads (short video + docs).
///
/// Why: callable still ships base64; keep clips short so Functions stay reliable.
const int kWorkspaceDocMaxUploadBytes = 9 * 1024 * 1024;

/// Max recorded clip length offered by the camera video picker.
const Duration kWorkspaceDocMaxVideoDuration = Duration(seconds: 45);
