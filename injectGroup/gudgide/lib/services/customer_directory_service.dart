import 'package:cloud_functions/cloud_functions.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/user_profile.dart';

/// Thrown when `getCustomerSafe` / `listCustomersSafe` fails (MFA, training, etc.).
class CustomerDirectoryException implements Exception {
  CustomerDirectoryException({required this.code, required this.message});

  final String code;
  final String message;

  /// Staff-facing copy for empty dossier / failed open.
  String get staffHint {
    final c = code.toLowerCase();
    final m = message.toLowerCase();
    if (c == 'failed-precondition' && m.contains('training')) {
      return 'Complete required Admin training (system + customers) before '
          'opening member dossiers.';
    }
    if (c == 'failed-precondition' &&
        (m.contains('mfa') || m.contains('second factor'))) {
      return 'Sign in again with MFA (authenticator / passkey), then reopen '
          'this customer.';
    }
    if (c == 'permission-denied') {
      return 'Ask a super admin to grant the Customers privilege '
          '(and contact/identity PII only if you need personal details).';
    }
    if (c == 'not-found') {
      return 'This member account was not found.';
    }
    return message;
  }

  @override
  String toString() => 'CustomerDirectoryException($code): $message';
}

/// One row in the Admin Customers directory (ops fields always; PII optional).
class CustomerDirectoryRow {
  const CustomerDirectoryRow({
    required this.uid,
    required this.planTier,
    required this.emailVerified,
    required this.corridor,
    required this.pathway,
    required this.identityLevel,
    required this.banned,
    required this.banStrikes,
    required this.accountStatus,
    this.createdAt,
    this.fullLegalName = '',
    this.email = '',
    this.profilePhotoUrl = '',
    this.serverOpaqueCode = '',
  });

  final String uid;
  final String planTier;
  final bool emailVerified;
  final String corridor;
  final String pathway;
  final int identityLevel;
  final bool banned;
  final int banStrikes;
  final String accountStatus;
  final DateTime? createdAt;

  /// Populated only when contact PII privilege returned them from the callable.
  final String fullLegalName;
  final String email;
  final String profilePhotoUrl;
  final String serverOpaqueCode;

  String opaqueCode() =>
      serverOpaqueCode.isNotEmpty ? serverOpaqueCode : customerOpaqueCode(uid);

  factory CustomerDirectoryRow.fromSafeMap(Map<String, dynamic> data) {
    final createdMs = data['createdAt'];
    return CustomerDirectoryRow(
      uid: '${data['uid'] ?? ''}'.trim(),
      planTier: '${data['planTier'] ?? 'free'}'.trim().toLowerCase(),
      emailVerified: data['emailVerified'] == true,
      corridor: '${data['corridor'] ?? ''}'.trim().toLowerCase(),
      pathway: '${data['pathway'] ?? ''}'.trim(),
      identityLevel:
          data['identityLevel'] is num ? (data['identityLevel'] as num).toInt() : 0,
      banned: data['banned'] == true,
      banStrikes:
          data['banStrikes'] is num ? (data['banStrikes'] as num).toInt() : 0,
      accountStatus: '${data['accountStatus'] ?? ''}'.trim(),
      createdAt: createdMs is num
          ? DateTime.fromMillisecondsSinceEpoch(createdMs.toInt())
          : null,
      fullLegalName: '${data['fullLegalName'] ?? ''}'.trim(),
      email: '${data['email'] ?? ''}'.trim().toLowerCase(),
      profilePhotoUrl: '${data['profilePhotoUrl'] ?? ''}'.trim(),
      serverOpaqueCode: '${data['opaqueCode'] ?? ''}'.trim(),
    );
  }
}

/// Cross-service rollup for one customer profile screen.
class CustomerServiceStats {
  const CustomerServiceStats({
    required this.row,
    required this.profile,
    this.journeyActiveStageId = '',
    this.journeyPathway = '',
    this.journeyReadiness = '',
    this.openFlags = 0,
    this.openEscalations = 0,
    this.openFeedback = 0,
    this.workspaceFallingBehind = false,
    this.workspaceStreak = 0,
    this.reputationPoints = 0,
    this.canViewContact = false,
    this.canViewIdentity = false,
    this.relocationProfile = const {},
    this.readinessStage = '',
    this.menusRaw = const {},
  });

  final CustomerDirectoryRow row;
  final UserProfile profile;
  final String journeyActiveStageId;
  final String journeyPathway;
  final String journeyReadiness;
  final int openFlags;
  final int openEscalations;
  final int openFeedback;
  final bool workspaceFallingBehind;
  final int workspaceStreak;
  final int reputationPoints;
  final bool canViewContact;
  final bool canViewIdentity;

  /// Journey companion gap fields (ops-safe strings from `getCustomerSafe`).
  final Map<String, String> relocationProfile;

  /// From `users/{uid}.readinessStage` when journey doc has none.
  final String readinessStage;

  /// Raw `menus` map from `getCustomerSafe` (five shell tabs).
  final Map<String, dynamic> menusRaw;
}

/// Loads customer directory + per-member service stats via Functions callables.
///
/// Why: App Store gate — staff must not client-read full `users/{uid}` docs.
class CustomerDirectoryService {
  CustomerDirectoryService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<List<CustomerDirectoryRow>> listDirectory({int limit = 40}) async {
    final result = await _functions.httpsCallable('listCustomersSafe').call({
      'limit': limit,
    });
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    final rows = (data['rows'] as List? ?? const [])
        .map((e) => CustomerDirectoryRow.fromSafeMap(
              Map<String, dynamic>.from(e as Map),
            ))
        .where((r) => r.uid.isNotEmpty)
        .toList();
    return rows;
  }

  Future<CustomerDirectoryRow?> byUid(String uid) async {
    final stats = await loadServiceStats(uid);
    return stats?.row;
  }

  /// Contact-PII search — server enforces privilege.
  Future<CustomerDirectoryRow?> byEmail(String rawEmail) async {
    final email = rawEmail.trim().toLowerCase();
    if (!email.contains('@')) return null;
    // Why: no email query on users for staff; scan recent ops-safe list is weak —
    // use getCustomerSafe only when uid known. Email search stays super-admin UX
    // via list + client filter when contact fields are present.
    final rows = await listDirectory(limit: 80);
    for (final r in rows) {
      if (r.email == email) return r;
    }
    return null;
  }

  Future<CustomerServiceStats?> loadServiceStats(
    String uid, {
    String? reason,
  }) async {
    final id = uid.trim();
    if (id.isEmpty) return null;
    late final Map<String, dynamic> data;
    try {
      final result = await _functions.httpsCallable('getCustomerSafe').call({
        'userId': id,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
      data = Map<String, dynamic>.from(result.data as Map? ?? {});
    } on FirebaseFunctionsException catch (e) {
      throw CustomerDirectoryException(
        code: e.code,
        message: e.message ?? e.code,
      );
    }
    if (data['ok'] != true) return null;
    final rowMap = Map<String, dynamic>.from(data['row'] as Map? ?? {});
    final contact = data['contact'] is Map
        ? Map<String, dynamic>.from(data['contact'] as Map)
        : const <String, dynamic>{};
    final identity = data['identity'] is Map
        ? Map<String, dynamic>.from(data['identity'] as Map)
        : const <String, dynamic>{};
    final merged = {
      ...rowMap,
      ...contact,
      ...identity,
    };
    final row = CustomerDirectoryRow.fromSafeMap(merged);
    final journey = data['journey'] is Map
        ? Map<String, dynamic>.from(data['journey'] as Map)
        : const <String, dynamic>{};
    final counts = data['counts'] is Map
        ? Map<String, dynamic>.from(data['counts'] as Map)
        : const <String, dynamic>{};
    final workspace = data['workspace'] is Map
        ? Map<String, dynamic>.from(data['workspace'] as Map)
        : const <String, dynamic>{};
    final relocationRaw = data['relocationProfile'] is Map
        ? Map<String, dynamic>.from(data['relocationProfile'] as Map)
        : const <String, dynamic>{};
    final relocation = <String, String>{};
    for (final e in relocationRaw.entries) {
      if (e.key == 'updatedAt') continue;
      final v = '${e.value}'.trim();
      if (v.isEmpty) continue;
      relocation[e.key] = v;
    }
    final readinessFromRow = '${rowMap['readinessStage'] ?? ''}'.trim();
    final journeyReadiness = '${journey['readinessStage'] ?? ''}'.trim();

    // Why: list/get may put the chat-face URL on `row` when contact PII is
    // allowed; identity layer still wins when present.
    final identityPhoto = '${identity['profilePhotoUrl'] ?? ''}'.trim();
    final photoUrl =
        identityPhoto.isNotEmpty ? identityPhoto : row.profilePhotoUrl.trim();
    final profile = UserProfile(
      uid: id,
      email: '${contact['email'] ?? ''}',
      fullLegalName: '${contact['fullLegalName'] ?? ''}',
      phoneUk: '${contact['phoneUk'] ?? ''}',
      phoneNg: '${contact['phoneNg'] ?? ''}',
      profilePhotoUrl: photoUrl,
      ukFullAddress: '${identity['ukFullAddress'] ?? ''}',
      ngFullAddress: '${identity['ngFullAddress'] ?? ''}',
      nin: '${identity['nin'] ?? ''}',
      passportNumber: '${identity['passportNumber'] ?? ''}',
      ukIdNumber: '${identity['ukIdNumber'] ?? ''}',
      planTier: row.planTier == 'plus' ? PlanTier.plus : PlanTier.free,
      emailVerified: row.emailVerified,
    );

    return CustomerServiceStats(
      row: row,
      profile: profile,
      journeyActiveStageId: '${journey['activeStageId'] ?? ''}'.trim(),
      journeyPathway: '${journey['pathway'] ?? row.pathway}'.trim(),
      journeyReadiness:
          journeyReadiness.isNotEmpty ? journeyReadiness : readinessFromRow,
      openFlags: counts['openFlags'] is num
          ? (counts['openFlags'] as num).toInt()
          : 0,
      openEscalations: counts['openEscalations'] is num
          ? (counts['openEscalations'] as num).toInt()
          : 0,
      openFeedback: counts['openFeedback'] is num
          ? (counts['openFeedback'] as num).toInt()
          : 0,
      workspaceFallingBehind: workspace['fallingBehind'] == true,
      workspaceStreak: workspace['streak'] is num
          ? (workspace['streak'] as num).toInt()
          : 0,
      reputationPoints: data['reputationPoints'] is num
          ? (data['reputationPoints'] as num).toInt()
          : 0,
      canViewContact: data['canViewContact'] == true,
      canViewIdentity: data['canViewIdentity'] == true,
      relocationProfile: relocation,
      readinessStage: readinessFromRow,
      menusRaw: data['menus'] is Map
          ? Map<String, dynamic>.from(data['menus'] as Map)
          : const {},
    );
  }
}
