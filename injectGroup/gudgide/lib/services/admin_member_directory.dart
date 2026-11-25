import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/services/customer_directory_service.dart';

/// Human-facing member identity for Admin (email / name — not raw UIDs).
class AdminMemberIdentity {
  const AdminMemberIdentity({
    required this.uid,
    required this.email,
    required this.fullLegalName,
    this.profilePhotoUrl = '',
    this.planTier = 'free',
    this.emailVerified = false,
  });

  final String uid;
  final String email;
  final String fullLegalName;
  final String profilePhotoUrl;
  final String planTier;
  final bool emailVerified;

  /// Registration label staff should read first (never a machine uid / M-code).
  String get registrationId {
    final e = email.trim();
    if (e.isNotEmpty) return e;
    final n = fullLegalName.trim();
    if (n.isNotEmpty) return n;
    return CustomerDisplay.planLabel(planTier);
  }

  String get displayName {
    final n = fullLegalName.trim();
    if (n.isNotEmpty) return n;
    final e = email.trim();
    if (e.isNotEmpty) return e.split('@').first;
    return CustomerDisplay.planLabel(planTier);
  }

  String get listLine {
    final n = fullLegalName.trim();
    final e = email.trim();
    if (n.isNotEmpty && e.isNotEmpty && n.toLowerCase() != e.toLowerCase()) {
      return '$n · $e';
    }
    return registrationId;
  }

  factory AdminMemberIdentity.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AdminMemberIdentity(
      uid: doc.id,
      email: '${data['email'] ?? ''}'.trim().toLowerCase(),
      fullLegalName: '${data['fullLegalName'] ?? ''}'.trim(),
      profilePhotoUrl: '${data['profilePhotoUrl'] ?? ''}'.trim(),
      planTier: '${data['planTier'] ?? 'free'}'.trim().toLowerCase(),
      emailVerified: data['emailVerified'] == true,
    );
  }

  factory AdminMemberIdentity.fromSafeRow(CustomerDirectoryRow row) {
    return AdminMemberIdentity(
      uid: row.uid,
      email: row.email,
      fullLegalName: row.fullLegalName,
      profilePhotoUrl: row.profilePhotoUrl,
      planTier: row.planTier,
      emailVerified: row.emailVerified,
    );
  }
}

/// Staff directory helpers via [CustomerDirectoryService] callables.
///
/// Super admin may still use Firestore for KPI counts / recent list.
class AdminMemberDirectory {
  AdminMemberDirectory({
    FirebaseFirestore? firestore,
    CustomerDirectoryService? customers,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _customers = customers ?? CustomerDirectoryService();

  final FirebaseFirestore _db;
  final CustomerDirectoryService _customers;
  final Map<String, AdminMemberIdentity> _byUid = {};

  Future<AdminMemberIdentity?> byUid(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return null;
    final cached = _byUid[id];
    if (cached != null) return cached;
    try {
      final row = await _customers.byUid(id);
      if (row == null) return null;
      final identity = AdminMemberIdentity.fromSafeRow(row);
      _byUid[id] = identity;
      return identity;
    } catch (_) {
      // Why: super admin may still fall back to a direct get.
      try {
        final snap = await _db.collection('users').doc(id).get();
        if (!snap.exists) return null;
        final identity = AdminMemberIdentity.fromDoc(snap);
        _byUid[id] = identity;
        return identity;
      } catch (_) {
        return null;
      }
    }
  }

  /// Look up by registration email (preferred staff input).
  Future<AdminMemberIdentity?> byEmail(String rawEmail) async {
    final email = InputValidators.normalizeEmail(rawEmail);
    if (!InputValidators.email(email).isOk) return null;
    try {
      final row = await _customers.byEmail(email);
      if (row != null) {
        final identity = AdminMemberIdentity.fromSafeRow(row);
        _byUid[identity.uid] = identity;
        return identity;
      }
    } catch (_) {
      /* fall through */
    }
    try {
      final snap = await _db
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      final identity = AdminMemberIdentity.fromDoc(snap.docs.first);
      _byUid[identity.uid] = identity;
      return identity;
    } catch (_) {
      return null;
    }
  }

  /// Accepts email or uid; email is preferred when it looks like an address.
  Future<AdminMemberIdentity?> resolve(String raw) async {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (value.contains('@')) {
      final byMail = await byEmail(value);
      if (byMail != null) return byMail;
    }
    return byUid(value);
  }

  Future<Map<String, AdminMemberIdentity>> resolveMany(
    Iterable<String> uids,
  ) async {
    final out = <String, AdminMemberIdentity>{};
    final missing = <String>[];
    for (final raw in uids) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      final cached = _byUid[id];
      if (cached != null) {
        out[id] = cached;
      } else {
        missing.add(id);
      }
    }
    await Future.wait(missing.map((id) async {
      final identity = await byUid(id);
      if (identity != null) out[id] = identity;
    }));
    return out;
  }

  Stream<List<AdminMemberIdentity>> watchRecentRegistrations({int limit = 8}) {
    // Why: staff cannot list users — use callable once; super admin may use
    // live Firestore when rules allow.
    return Stream.fromFuture(() async {
      try {
        final rows = await _customers.listDirectory(limit: limit);
        final identities =
            rows.map(AdminMemberIdentity.fromSafeRow).toList();
        for (final r in identities) {
          _byUid[r.uid] = r;
        }
        return identities;
      } catch (_) {
        final snap = await _db
            .collection('users')
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .get();
        final rows = snap.docs.map(AdminMemberIdentity.fromDoc).toList();
        for (final r in rows) {
          _byUid[r.uid] = r;
        }
        return rows;
      }
    }());
  }

  Future<int> countUsers({String? planTier, bool? emailVerified}) async {
    try {
      Query<Map<String, dynamic>> q = _db.collection('users');
      if (planTier != null) {
        q = q.where('planTier', isEqualTo: planTier);
      }
      if (emailVerified != null) {
        q = q.where('emailVerified', isEqualTo: emailVerified);
      }
      final agg = await q.count().get();
      return agg.count ?? 0;
    } catch (_) {
      final rows = await _customers.listDirectory(limit: 80);
      return rows.where((r) {
        if (planTier != null && r.planTier != planTier) return false;
        if (emailVerified != null && r.emailVerified != emailVerified) {
          return false;
        }
        return true;
      }).length;
    }
  }
}
