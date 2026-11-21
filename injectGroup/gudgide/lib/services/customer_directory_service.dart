import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/user_profile.dart';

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

  /// Populated from Firestore; UI must gate via [CustomerDisplay].
  final String fullLegalName;
  final String email;
  final String profilePhotoUrl;

  String opaqueCode() => customerOpaqueCode(uid);

  factory CustomerDirectoryRow.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final created = data['createdAt'];
    final identity = data['identityLevel'];
    final strikes = data['banStrikes'];
    return CustomerDirectoryRow(
      uid: doc.id,
      planTier: '${data['planTier'] ?? 'free'}'.trim().toLowerCase(),
      emailVerified: data['emailVerified'] == true,
      corridor: '${data['corridor'] ?? ''}'.trim().toLowerCase(),
      pathway: '${data['pathway'] ?? ''}'.trim(),
      identityLevel: identity is num ? identity.toInt() : 0,
      banned: data['banned'] == true,
      banStrikes: strikes is num ? strikes.toInt() : 0,
      accountStatus: '${data['accountStatus'] ?? ''}'.trim(),
      createdAt: created is Timestamp ? created.toDate() : null,
      fullLegalName: '${data['fullLegalName'] ?? ''}'.trim(),
      email: '${data['email'] ?? ''}'.trim().toLowerCase(),
      profilePhotoUrl: '${data['profilePhotoUrl'] ?? ''}'.trim(),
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
}

/// Loads customer directory + per-member service stats for Admin CRM.
class CustomerDirectoryService {
  CustomerDirectoryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<CustomerDirectoryRow>> watchDirectory({int limit = 40}) {
    return _db
        .collection('users')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(CustomerDirectoryRow.fromDoc).toList());
  }

  Future<CustomerDirectoryRow?> byUid(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return null;
    final snap = await _db.collection('users').doc(id).get();
    if (!snap.exists) return null;
    return CustomerDirectoryRow.fromDoc(snap);
  }

  /// Super-admin email search; staff should not call this with raw email UX.
  Future<CustomerDirectoryRow?> byEmail(String rawEmail) async {
    final email = rawEmail.trim().toLowerCase();
    if (!email.contains('@')) return null;
    final snap = await _db
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return CustomerDirectoryRow.fromDoc(snap.docs.first);
  }

  Future<CustomerServiceStats?> loadServiceStats(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return null;
    final userSnap = await _db.collection('users').doc(id).get();
    if (!userSnap.exists) return null;
    final row = CustomerDirectoryRow.fromDoc(userSnap);
    final data = userSnap.data() ?? const <String, dynamic>{};
    final profile = UserProfile.fromFirestore(data, uid: id);

    String journeyActive = '';
    String journeyPathway = '';
    String journeyReadiness = '';
    try {
      final j = await _db.collection('journeys').doc(id).get();
      if (j.exists) {
        final jd = j.data() ?? const <String, dynamic>{};
        journeyActive = '${jd['activeStageId'] ?? ''}'.trim();
        journeyPathway = '${jd['pathway'] ?? ''}'.trim();
        journeyReadiness = '${jd['readinessStage'] ?? ''}'.trim();
      }
    } catch (_) {
      // Why: missing journey doc is normal for brand-new registrations.
    }

    Future<int> countOpen(Query<Map<String, dynamic>> q) async {
      try {
        final agg = await q.count().get();
        return agg.count ?? 0;
      } catch (_) {
        final snap = await q.limit(25).get();
        return snap.docs.length;
      }
    }

    final openFlags = await countOpen(
      _db
          .collection('moderationFlags')
          .where('userId', isEqualTo: id)
          .where('status', isEqualTo: 'open'),
    );
    final openEscalations = await countOpen(
      _db
          .collection('escalations')
          .where('userId', isEqualTo: id)
          .where('status', isEqualTo: 'open'),
    );
    final openFeedback = await countOpen(
      _db
          .collection('feedback')
          .where('userId', isEqualTo: id)
          .where('status', isEqualTo: 'open'),
    );

    var fallingBehind = false;
    var streak = 0;
    try {
      final meta = await _db
          .collection('users')
          .doc(id)
          .collection('workspaceMeta')
          .doc('state')
          .get();
      if (meta.exists) {
        final md = meta.data() ?? const <String, dynamic>{};
        fallingBehind = md['fallingBehind'] == true;
        final s = md['streak'];
        streak = s is num ? s.toInt() : 0;
      }
    } catch (_) {
      // Workspace meta is optional.
    }

    final rep = data['reputation'];
    var points = 0;
    if (rep is Map) {
      final p = rep['points'];
      points = p is num ? p.toInt() : 0;
    }

    return CustomerServiceStats(
      row: row,
      profile: profile,
      journeyActiveStageId: journeyActive,
      journeyPathway: journeyPathway.isNotEmpty ? journeyPathway : row.pathway,
      journeyReadiness: journeyReadiness,
      openFlags: openFlags,
      openEscalations: openEscalations,
      openFeedback: openFeedback,
      workspaceFallingBehind: fallingBehind,
      workspaceStreak: streak,
      reputationPoints: points,
    );
  }
}
