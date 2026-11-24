import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/session_state.dart';

/// Result of enabling / disabling the Admin dashboard switch.
class AdminSwitchResult {
  const AdminSwitchResult({required this.ok, this.message});

  final bool ok;
  final String? message;
}

/// One `adminInvites/{email}` row for the Team tab.
class AdminInviteRecord {
  const AdminInviteRecord({
    required this.email,
    required this.role,
    this.partnerId,
    this.departmentId,
    this.departmentLabel,
    this.teamId,
    this.teamLabel,
    this.suggestedPrivilegePackId,
    this.status,
    this.createdAt,
    this.acceptedAt,
    this.expiresAt,
    this.invitedByUid,
  });

  final String email;
  final String role;
  final String? partnerId;
  final String? departmentId;
  final String? departmentLabel;
  final String? teamId;
  final String? teamLabel;
  final String? suggestedPrivilegePackId;
  final String? status;
  final DateTime? createdAt;
  final DateTime? acceptedAt;
  final DateTime? expiresAt;
  final String? invitedByUid;

  bool get isAccepted => acceptedAt != null || status == 'accepted';

  bool get isExpired {
    if (isAccepted) return false;
    if (status == 'expired') return true;
    final exp = expiresAt;
    if (exp == null) return false;
    return exp.isBefore(DateTime.now());
  }

  String get statusLabel {
    if (isAccepted) return 'accepted';
    if (status == 'revoked') return 'revoked';
    if (isExpired) return 'expired';
    return 'pending';
  }

  factory AdminInviteRecord.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    DateTime? ts(String key) {
      final v = data[key];
      return v is Timestamp ? v.toDate() : null;
    }

    final departmentId = data['departmentId']?.toString();
    final teamId = data['teamId']?.toString();
    return AdminInviteRecord(
      email: _normalizeEmail('${data['email'] ?? doc.id}'),
      role: '${data['role'] ?? 'staff'}',
      partnerId: data['partnerId']?.toString(),
      departmentId: departmentId,
      departmentLabel: data['departmentLabel']?.toString() ??
          GudGideOrg.departmentLabel(departmentId),
      teamId: teamId,
      teamLabel: data['teamLabel']?.toString() ??
          GudGideOrg.teamLabel(departmentId, teamId),
      suggestedPrivilegePackId:
          data['suggestedPrivilegePackId']?.toString(),
      status: data['status']?.toString(),
      createdAt: ts('createdAt'),
      acceptedAt: ts('acceptedAt'),
      expiresAt: ts('expiresAt'),
      invitedByUid: data['invitedByUid']?.toString(),
    );
  }
}

/// First-claimer superAdmin + invite-gated Staff / admin switch.
abstract class AdminAccessClient {
  Future<void> refreshAccess(SessionState session);

  Future<AdminSwitchResult> setAdminEnabled(
    SessionState session, {
    required bool enabled,
  });

  Future<AdminSwitchResult> inviteStaff(
    SessionState session, {
    required String email,
    required String departmentId,
    String? teamId,
  });

  Future<AdminSwitchResult> resendInvite(
    SessionState session, {
    required String email,
  });

  Stream<List<AdminInviteRecord>> watchInvites({int limit = 50});

  Future<AdminSwitchResult> revokeInvite(
    SessionState session, {
    required String email,
  });

  /// Super admin: replace assignable Admin privileges for a staff uid.
  Future<AdminSwitchResult> setStaffPrivileges(
    SessionState session, {
    required String userId,
    required List<String> privileges,
    Map<String, Map<String, dynamic>>? privilegeMeta,
  });

  /// Super admin: assign account roles (staff / partner / superAdmin).
  Future<AdminSwitchResult> setStaffRoles(
    SessionState session, {
    required String userId,
    required List<String> roles,
  });

  /// Staff users eligible for privilege editing (uid → email / name).
  Stream<List<StaffPrivilegeRow>> watchStaffMembers({int limit = 40});
}

/// One staff row for the Team privileges editor.
class StaffPrivilegeRow {
  const StaffPrivilegeRow({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.privileges,
    required this.roles,
    this.departmentLabel = '',
    this.teamLabel = '',
  });

  final String uid;
  final String email;
  final String displayName;
  final List<String> privileges;
  final List<String> roles;
  final String departmentLabel;
  final String teamLabel;
}

/// Process-wide store so Fake clients share claim/invite state in tests.
class InMemoryAdminStore {
  InMemoryAdminStore();

  static final InMemoryAdminStore instance = InMemoryAdminStore();

  String? superAdminUid;
  String? superAdminEmail;
  final Map<String, List<String>> rolesByUid = {};
  final Map<String, List<String>?> privilegesByUid = {};
  final Map<String, String> invitesByEmail = {};
  final Map<String, String> emailsByUid = {};

  void reset() {
    superAdminUid = null;
    superAdminEmail = null;
    rolesByUid.clear();
    privilegesByUid.clear();
    invitesByEmail.clear();
    emailsByUid.clear();
  }
}

/// Offline / widget-test stand-in (shared [InMemoryAdminStore]).
class FakeAdminAccess implements AdminAccessClient {
  FakeAdminAccess({InMemoryAdminStore? store})
      : _store = store ?? InMemoryAdminStore.instance;

  final InMemoryAdminStore _store;
  final Map<String, AdminInviteRecord> _inviteMeta = {};

  @override
  Future<void> refreshAccess(SessionState session) async {
    final email = _normalizeEmail(session.profile.email);
    final uid = session.profile.uid;
    final claimed = _store.superAdminUid != null;
    final roles = uid == null
        ? const <String>[]
        : List<String>.from(_store.rolesByUid[uid] ?? const []);
    final invited =
        email.isNotEmpty && _store.invitesByEmail.containsKey(email);
    final isSuper = roles.contains('superAdmin');
    final isStaffRole =
        roles.contains('staff') || roles.contains('partner') || isSuper;
    final canSee = email.isEmpty
        ? false
        : !claimed || isSuper || isStaffRole || invited;
    final stored = uid == null ? null : _store.privilegesByUid[uid];
    final privileges = effectiveAdminPrivileges(
      roles: roles,
      storedPrivileges: stored,
    );

    session.applyAdminAccess(
      roles: roles,
      bootstrapClaimed: claimed,
      canSeeAdminSwitch: canSee,
      // Why: keep Admin tab on when role already granted; invitees stay off until switch.
      isAdmin: isStaffRole,
      adminPrivileges: privileges,
    );
  }

  @override
  Future<AdminSwitchResult> setAdminEnabled(
    SessionState session, {
    required bool enabled,
  }) async {
    final email = _normalizeEmail(session.profile.email);
    final uid = session.profile.uid;
    if (email.isEmpty || uid == null) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Sign in with a verified email before enabling admin.',
      );
    }

    if (!enabled) {
      // Why: superAdmin keeps the role; switch only hides the Admin tab.
      if ((_store.rolesByUid[uid] ?? const []).contains('superAdmin')) {
        session.applyAdminAccess(
          roles: _store.rolesByUid[uid] ?? const ['superAdmin'],
          bootstrapClaimed: true,
          canSeeAdminSwitch: true,
          isAdmin: false,
          adminPrivileges: effectiveAdminPrivileges(
            roles: _store.rolesByUid[uid] ?? const ['superAdmin'],
            storedPrivileges: _store.privilegesByUid[uid],
          ),
        );
        return const AdminSwitchResult(ok: true);
      }
      final roles = List<String>.from(_store.rolesByUid[uid] ?? const []);
      roles.removeWhere((r) => r == 'staff' || r == 'partner');
      _store.rolesByUid[uid] = roles;
      await refreshAccess(session);
      session.applyAdminAccess(
        roles: roles,
        bootstrapClaimed: _store.superAdminUid != null,
        canSeeAdminSwitch: session.canSeeAdminSwitch,
        isAdmin: false,
      );
      return const AdminSwitchResult(ok: true);
    }

    if (_store.superAdminUid == null) {
      _store.superAdminUid = uid;
      _store.superAdminEmail = email;
      _store.rolesByUid[uid] = ['superAdmin'];
      session.applyAdminAccess(
        roles: const ['superAdmin'],
        bootstrapClaimed: true,
        canSeeAdminSwitch: true,
        isAdmin: true,
      );
      return const AdminSwitchResult(ok: true);
    }

    if (_store.superAdminUid == uid ||
        (_store.rolesByUid[uid] ?? const []).contains('superAdmin')) {
      session.applyAdminAccess(
        roles: const ['superAdmin'],
        bootstrapClaimed: true,
        canSeeAdminSwitch: true,
        isAdmin: true,
      );
      return const AdminSwitchResult(ok: true);
    }

    if (!_store.invitesByEmail.containsKey(email)) {
      await refreshAccess(session);
      return const AdminSwitchResult(
        ok: false,
        message: 'Admin access is locked. Ask the super admin for an invite.',
      );
    }

    final role = _store.invitesByEmail[email] ?? 'staff';
    final roles = List<String>.from(_store.rolesByUid[uid] ?? const []);
    if (!roles.contains(role)) roles.add(role);
    _store.rolesByUid[uid] = roles;
    final inviteMeta = _inviteMeta[email];
    if (inviteMeta != null && inviteMeta.isExpired) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Invite expired — ask the super admin to resend',
      );
    }
    final dept = GudGideOrg.departmentById(inviteMeta?.departmentId);
    final team = GudGideOrg.teamById(
      inviteMeta?.departmentId,
      inviteMeta?.teamId,
    );
    if (dept != null) {
      session.patchProfile(
        (cur) => cur.copyWith(
          staffDepartment: dept.label,
          staffDepartmentId: dept.id,
          staffTeam: team?.label ?? '',
          staffTeamId: team?.id ?? '',
        ),
      );
    }
    final packId = inviteMeta?.suggestedPrivilegePackId ??
        dept?.suggestedPrivilegePackId;
    final pack =
        packId == null ? null : AdminPrivilegePacks.byId(packId);
    if (pack != null && role == 'staff') {
      _store.privilegesByUid[uid] = List<String>.from(pack.privileges);
    }
    if (inviteMeta != null) {
      _inviteMeta[email] = AdminInviteRecord(
        email: inviteMeta.email,
        role: inviteMeta.role,
        departmentId: inviteMeta.departmentId,
        departmentLabel: inviteMeta.departmentLabel,
        teamId: inviteMeta.teamId,
        teamLabel: inviteMeta.teamLabel,
        suggestedPrivilegePackId: inviteMeta.suggestedPrivilegePackId,
        status: 'accepted',
        createdAt: inviteMeta.createdAt,
        acceptedAt: DateTime.now(),
        expiresAt: inviteMeta.expiresAt,
        invitedByUid: inviteMeta.invitedByUid,
      );
    }
    final privileges = effectiveAdminPrivileges(
      roles: roles,
      storedPrivileges: _store.privilegesByUid[uid],
    );
    session.applyAdminAccess(
      roles: roles,
      bootstrapClaimed: true,
      canSeeAdminSwitch: true,
      isAdmin: true,
      adminPrivileges: privileges,
    );
    final packNote = pack == null
        ? null
        : 'Privileges applied: ${pack.label}';
    return AdminSwitchResult(ok: true, message: packNote);
  }

  @override
  Future<AdminSwitchResult> inviteStaff(
    SessionState session, {
    required String email,
    required String departmentId,
    String? teamId,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can invite staff.',
      );
    }
    final normalized = _normalizeEmail(email);
    if (normalized.isEmpty || !normalized.contains('@')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Enter a valid staff email.',
      );
    }
    final dept = GudGideOrg.departmentById(departmentId);
    if (dept == null) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Pick a department for this invite.',
      );
    }
    final team = GudGideOrg.teamById(dept.id, teamId);
    final packId = dept.suggestedPrivilegePackId;
    final pack = packId == null ? null : AdminPrivilegePacks.byId(packId);
    _store.invitesByEmail[normalized] = 'staff';
    _inviteMeta[normalized] = AdminInviteRecord(
      email: normalized,
      role: 'staff',
      departmentId: dept.id,
      departmentLabel: dept.label,
      teamId: team?.id,
      teamLabel: team?.label,
      suggestedPrivilegePackId: packId,
      status: 'pending',
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(days: 14)),
    );
    if (!session.staffEmails.contains(normalized)) {
      session.inviteStaff(normalized);
    }
    return AdminSwitchResult(
      ok: true,
      message: pack == null
          ? null
          : 'Invite sent · ${pack.label} will apply on accept',
    );
  }

  @override
  Future<AdminSwitchResult> resendInvite(
    SessionState session, {
    required String email,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can resend invites.',
      );
    }
    final normalized = _normalizeEmail(email);
    final existing = _inviteMeta[normalized];
    if (existing == null) {
      return const AdminSwitchResult(ok: false, message: 'Invite not found');
    }
    if (existing.isAccepted) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Invite already accepted',
      );
    }
    _inviteMeta[normalized] = AdminInviteRecord(
      email: existing.email,
      role: existing.role,
      departmentId: existing.departmentId,
      departmentLabel: existing.departmentLabel,
      teamId: existing.teamId,
      teamLabel: existing.teamLabel,
      suggestedPrivilegePackId: existing.suggestedPrivilegePackId,
      status: 'pending',
      createdAt: existing.createdAt,
      expiresAt: DateTime.now().add(const Duration(days: 14)),
      invitedByUid: existing.invitedByUid,
    );
    return const AdminSwitchResult(ok: true, message: 'Invite resent');
  }

  @override
  Stream<List<AdminInviteRecord>> watchInvites({int limit = 50}) async* {
    final rows = _inviteMeta.values.toList()
      ..sort(
        (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      );
    yield rows.take(limit).toList();
  }

  @override
  Future<AdminSwitchResult> revokeInvite(
    SessionState session, {
    required String email,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can revoke invites.',
      );
    }
    final normalized = _normalizeEmail(email);
    _store.invitesByEmail.remove(normalized);
    _inviteMeta.remove(normalized);
    session.replaceStaffEmails(
      session.staffEmails.where((e) => e != normalized).toList(),
    );
    return const AdminSwitchResult(ok: true);
  }

  @override
  Future<AdminSwitchResult> setStaffPrivileges(
    SessionState session, {
    required String userId,
    required List<String> privileges,
    Map<String, Map<String, dynamic>>? privilegeMeta,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can change privileges.',
      );
    }
    final uid = userId.trim();
    if (uid.isEmpty) {
      return const AdminSwitchResult(ok: false, message: 'User required');
    }
    final roles = _store.rolesByUid[uid] ?? const <String>[];
    if (roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Super admin always has full privileges.',
      );
    }
    if (!roles.contains('staff')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Privileges apply to staff accounts only.',
      );
    }
    final allowed = AdminPrivilege.assignable.toSet();
    final next = expandLegacyPrivileges(privileges)
        .where(allowed.contains)
        .toSet()
        .toList()
      ..sort();
    _store.privilegesByUid[uid] = next;
    return const AdminSwitchResult(ok: true);
  }

  @override
  Future<AdminSwitchResult> setStaffRoles(
    SessionState session, {
    required String userId,
    required List<String> roles,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can change roles.',
      );
    }
    final uid = userId.trim();
    if (uid.isEmpty) {
      return const AdminSwitchResult(ok: false, message: 'User required');
    }
    if (uid == session.profile.uid) {
      return const AdminSwitchResult(
        ok: false,
        message: 'You cannot change your own roles from here.',
      );
    }
    final allowed = {'staff', 'superAdmin', 'partner'};
    final next = roles
        .map((e) => e.trim())
        .where(allowed.contains)
        .toSet()
        .toList();
    if (next.contains('superAdmin') && !next.contains('staff')) {
      next.add('staff');
    }
    if (next.isEmpty) {
      return const AdminSwitchResult(
        ok: false,
        message: 'At least one role is required.',
      );
    }
    next.sort();
    final wasSuper =
        (_store.rolesByUid[uid] ?? const []).contains('superAdmin');
    if (wasSuper && !next.contains('superAdmin')) {
      final otherSupers = _store.rolesByUid.entries
          .where((e) => e.key != uid && e.value.contains('superAdmin'))
          .length;
      if (otherSupers == 0) {
        return const AdminSwitchResult(
          ok: false,
          message: 'Cannot remove the last super admin.',
        );
      }
    }
    _store.rolesByUid[uid] = next;
    return const AdminSwitchResult(ok: true);
  }

  @override
  Stream<List<StaffPrivilegeRow>> watchStaffMembers({int limit = 40}) async* {
    final rows = <StaffPrivilegeRow>[];
    for (final e in _store.rolesByUid.entries) {
      final roles = e.value;
      if (!roles.contains('staff') || roles.contains('superAdmin')) continue;
      final email = _store.emailsByUid[e.key] ?? '';
      final stored = _store.privilegesByUid[e.key];
      rows.add(
        StaffPrivilegeRow(
          uid: e.key,
          email: email,
          displayName: email.isNotEmpty ? email.split('@').first : e.key,
          privileges: effectiveAdminPrivileges(
            roles: roles,
            storedPrivileges: stored,
          ),
          roles: roles,
        ),
      );
    }
    rows.sort((a, b) => a.email.compareTo(b.email));
    yield rows.take(limit).toList();
  }
}

/// Firestore-backed first-claimer + invite gate.
class AdminAccessService implements AdminAccessClient {
  AdminAccessService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> get _bootstrapRef =>
      _db.collection('config').doc('adminBootstrap');

  DocumentReference<Map<String, dynamic>> _inviteRef(String email) =>
      _db.collection('adminInvites').doc(_normalizeEmail(email));

  @override
  Future<void> refreshAccess(SessionState session) async {
    final user = _auth.currentUser;
    final email = _normalizeEmail(session.profile.email.isNotEmpty
        ? session.profile.email
        : user?.email ?? '');
    final uid = session.profile.uid ?? user?.uid;

    var claimed = false;
    try {
      final boot = await _bootstrapRef.get();
      claimed = boot.exists;
    } catch (e, st) {
      debugPrint('admin bootstrap read failed: $e\n$st');
    }

    var roles = List<String>.from(session.roles);
    List<String>? storedPrivileges;
    Map<String, DateTime?> privilegeMetaExpires = {};
    if (uid != null) {
      try {
        final snap = await _db.collection('users').doc(uid).get();
        final data = snap.data();
        if (data != null && data['roles'] is List) {
          roles = (data['roles'] as List).map((e) => '$e').toList();
        }
        storedPrivileges = parseStoredAdminPrivileges(data?['adminPrivileges']);
        privilegeMetaExpires =
            parsePrivilegeMeta(data?['adminPrivilegeMeta']);
      } catch (e, st) {
        debugPrint('admin roles read failed: $e\n$st');
      }
    }

    var invited = false;
    if (email.isNotEmpty) {
      try {
        final invite = await _inviteRef(email).get();
        invited = invite.exists;
      } catch (e, st) {
        debugPrint('admin invite read failed: $e\n$st');
      }
    }

    final isSuper = roles.contains('superAdmin');
    final isStaff =
        roles.contains('staff') || roles.contains('partner') || isSuper;
    final canSee = email.isEmpty
        ? false
        : !claimed || isSuper || roles.contains('staff') ||
            roles.contains('partner') ||
            invited;
    final privileges = effectiveAdminPrivileges(
      roles: roles,
      storedPrivileges: storedPrivileges,
      privilegeMetaExpiresAt: privilegeMetaExpires,
    );

    session.applyAdminAccess(
      roles: roles,
      bootstrapClaimed: claimed,
      canSeeAdminSwitch: canSee,
      isAdmin: isStaff,
      adminPrivileges: privileges,
    );

    try {
      final invites = await _db
          .collection('adminInvites')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      session.replaceStaffEmails(
        invites.docs
            .map((d) => _normalizeEmail('${d.data()['email'] ?? d.id}'))
            .where((e) => e.isNotEmpty)
            .toList(),
      );
    } catch (_) {
      // Why: invite list is superAdmin-only; ignore for customers.
    }
  }

  @override
  Future<AdminSwitchResult> setAdminEnabled(
    SessionState session, {
    required bool enabled,
  }) async {
    final user = _auth.currentUser;
    final email = _normalizeEmail(session.profile.email.isNotEmpty
        ? session.profile.email
        : user?.email ?? '');
    final uid = session.profile.uid ?? user?.uid;
    if (email.isEmpty || uid == null || user == null) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Sign in with a verified email before enabling admin.',
      );
    }

    if (!enabled) {
      session.applyAdminAccess(
        roles: session.roles,
        bootstrapClaimed: session.adminBootstrapClaimed,
        canSeeAdminSwitch: session.canSeeAdminSwitch,
        isAdmin: false,
      );
      return const AdminSwitchResult(ok: true);
    }

    try {
      final boot = await _bootstrapRef.get();
      if (!boot.exists) {
        await _db.runTransaction((tx) async {
          final fresh = await tx.get(_bootstrapRef);
          if (fresh.exists) {
            throw StateError('bootstrap_already_claimed');
          }
          tx.set(_bootstrapRef, {
            'superAdminUid': uid,
            'superAdminEmail': email,
            'claimedAt': FieldValue.serverTimestamp(),
          });
          tx.set(
            _db.collection('users').doc(uid),
            {
              'roles': ['superAdmin'],
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        });
        session.applyAdminAccess(
          roles: const ['superAdmin'],
          bootstrapClaimed: true,
          canSeeAdminSwitch: true,
          isAdmin: true,
        );
        return const AdminSwitchResult(ok: true);
      }

      final data = boot.data();
      final ownerUid = data?['superAdminUid'] as String?;
      if (ownerUid == uid || session.roles.contains('superAdmin')) {
        await _db.collection('users').doc(uid).set({
          'roles': ['superAdmin'],
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        session.applyAdminAccess(
          roles: const ['superAdmin'],
          bootstrapClaimed: true,
          canSeeAdminSwitch: true,
          isAdmin: true,
        );
        return const AdminSwitchResult(ok: true);
      }

      final invite = await _inviteRef(email).get();
      if (!invite.exists) {
        await refreshAccess(session);
        return const AdminSwitchResult(
          ok: false,
          message: 'Admin access is locked. Ask the super admin for an invite.',
        );
      }

      // Why: Functions owns pack auto-grant + audit; client must not forge privileges.
      try {
        final response =
            await _functions.httpsCallable('acceptStaffInvite').call({
          'email': email,
        });
        final data = Map<String, dynamic>.from(response.data as Map? ?? {});
        if (data['ok'] != true) {
          return const AdminSwitchResult(
            ok: false,
            message: 'Could not accept invite.',
          );
        }
        final rolesRaw = data['roles'];
        final nextRoles = rolesRaw is List
            ? rolesRaw.map((e) => '$e').toList()
            : List<String>.from(session.roles);
        final deptId = data['departmentId']?.toString();
        final teamId = data['teamId']?.toString();
        final dept = GudGideOrg.departmentById(deptId);
        final team = GudGideOrg.teamById(dept?.id, teamId);
        if (dept != null) {
          session.patchProfile(
            (cur) => cur.copyWith(
              staffDepartment: dept.label,
              staffDepartmentId: dept.id,
              staffTeam: team?.label ?? '',
              staffTeamId: team?.id ?? '',
            ),
          );
        }
        final privRaw = data['privileges'];
        final privileges = privRaw is List
            ? privRaw.map((e) => '$e').toList()
            : effectiveAdminPrivileges(
                roles: nextRoles,
                storedPrivileges: session.adminPrivileges,
              );
        session.applyAdminAccess(
          roles: nextRoles,
          bootstrapClaimed: true,
          canSeeAdminSwitch: true,
          isAdmin: true,
          adminPrivileges: privileges,
        );
        final packLabel = data['packLabel']?.toString();
        return AdminSwitchResult(
          ok: true,
          message: (packLabel != null && packLabel.isNotEmpty)
              ? 'Privileges applied: $packLabel'
              : null,
        );
      } on FirebaseFunctionsException catch (e) {
        return AdminSwitchResult(
          ok: false,
          message: e.message ?? e.code,
        );
      }
    } on FirebaseException catch (e) {
      debugPrint('admin setAdminEnabled failed: ${e.code} ${e.message}');
      return AdminSwitchResult(
        ok: false,
        message: e.message ?? 'Could not update admin access (${e.code}).',
      );
    } catch (e) {
      if ('$e'.contains('bootstrap_already_claimed')) {
        await refreshAccess(session);
        return const AdminSwitchResult(
          ok: false,
          message: 'Admin access is locked. Ask the super admin for an invite.',
        );
      }
      debugPrint('admin setAdminEnabled failed: $e');
      return AdminSwitchResult(
        ok: false,
        message: 'Could not update admin access.',
      );
    }
  }

  @override
  Future<AdminSwitchResult> inviteStaff(
    SessionState session, {
    required String email,
    required String departmentId,
    String? teamId,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can invite staff.',
      );
    }
    final normalized = _normalizeEmail(email);
    if (normalized.isEmpty || !normalized.contains('@')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Enter a valid staff email.',
      );
    }
    final dept = GudGideOrg.departmentById(departmentId);
    if (dept == null) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Pick a department for this invite.',
      );
    }
    try {
      final response = await _functions.httpsCallable('inviteStaff').call({
        'email': normalized,
        'departmentId': dept.id,
        'teamId': teamId,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      if (data['ok'] == true) {
        if (!session.staffEmails.contains(normalized)) {
          session.inviteStaff(normalized);
        }
        final packLabel = data['packLabel']?.toString();
        return AdminSwitchResult(
          ok: true,
          message: (packLabel != null && packLabel.isNotEmpty)
              ? 'Invite sent · $packLabel will apply on accept'
              : 'Invite sent. $normalized will see Staff / admin in Settings.',
        );
      }
      return const AdminSwitchResult(ok: false, message: 'Invite failed.');
    } on FirebaseFunctionsException catch (e) {
      return AdminSwitchResult(ok: false, message: e.message ?? e.code);
    } on FirebaseException catch (e) {
      return AdminSwitchResult(
        ok: false,
        message: e.message ?? 'Invite failed (${e.code}).',
      );
    }
  }

  @override
  Future<AdminSwitchResult> resendInvite(
    SessionState session, {
    required String email,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can resend invites.',
      );
    }
    final normalized = _normalizeEmail(email);
    try {
      final response =
          await _functions.httpsCallable('resendStaffInvite').call({
        'email': normalized,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      if (data['ok'] == true) {
        return const AdminSwitchResult(ok: true, message: 'Invite resent');
      }
      return const AdminSwitchResult(ok: false, message: 'Resend failed.');
    } on FirebaseFunctionsException catch (e) {
      return AdminSwitchResult(ok: false, message: e.message ?? e.code);
    }
  }

  @override
  Stream<List<AdminInviteRecord>> watchInvites({int limit = 50}) {
    return _db
        .collection('adminInvites')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs.map(AdminInviteRecord.fromDoc).toList(),
        );
  }

  @override
  Future<AdminSwitchResult> revokeInvite(
    SessionState session, {
    required String email,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can revoke invites.',
      );
    }
    final normalized = _normalizeEmail(email);
    try {
      final response =
          await _functions.httpsCallable('revokeAdminInvite').call({
        'email': normalized,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      if (data['ok'] == true) {
        session.replaceStaffEmails(
          session.staffEmails.where((e) => e != normalized).toList(),
        );
        return const AdminSwitchResult(ok: true);
      }
      return const AdminSwitchResult(ok: false, message: 'Revoke failed.');
    } on FirebaseFunctionsException catch (e) {
      return AdminSwitchResult(ok: false, message: e.message ?? e.code);
    } on FirebaseException catch (e) {
      // Fallback: direct delete when callable unavailable (rules allow superAdmin).
      try {
        await _inviteRef(normalized).delete();
        session.replaceStaffEmails(
          session.staffEmails.where((e) => e != normalized).toList(),
        );
        return const AdminSwitchResult(ok: true);
      } catch (_) {
        return AdminSwitchResult(
          ok: false,
          message: e.message ?? 'Revoke failed (${e.code}).',
        );
      }
    }
  }

  @override
  Future<AdminSwitchResult> setStaffPrivileges(
    SessionState session, {
    required String userId,
    required List<String> privileges,
    Map<String, Map<String, dynamic>>? privilegeMeta,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can change privileges.',
      );
    }
    final uid = userId.trim();
    if (uid.isEmpty) {
      return const AdminSwitchResult(ok: false, message: 'User required');
    }
    try {
      final payload = <String, dynamic>{
        'userId': uid,
        'privileges': privileges,
      };
      if (privilegeMeta != null && privilegeMeta.isNotEmpty) {
        payload['privilegeMeta'] = privilegeMeta;
      }
      final response =
          await _functions.httpsCallable('setAdminPrivileges').call(payload);
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      if (data['ok'] == true) {
        return const AdminSwitchResult(ok: true);
      }
      return const AdminSwitchResult(
        ok: false,
        message: 'Could not update privileges.',
      );
    } on FirebaseFunctionsException catch (e) {
      return AdminSwitchResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminSwitchResult(ok: false, message: '$e');
    }
  }

  @override
  Future<AdminSwitchResult> setStaffRoles(
    SessionState session, {
    required String userId,
    required List<String> roles,
  }) async {
    if (!session.roles.contains('superAdmin')) {
      return const AdminSwitchResult(
        ok: false,
        message: 'Only the super admin can change roles.',
      );
    }
    final uid = userId.trim();
    if (uid.isEmpty) {
      return const AdminSwitchResult(ok: false, message: 'User required');
    }
    try {
      final response = await _functions.httpsCallable('setStaffRoles').call({
        'userId': uid,
        'roles': roles,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      if (data['ok'] == true) {
        return const AdminSwitchResult(ok: true);
      }
      return const AdminSwitchResult(
        ok: false,
        message: 'Could not update roles.',
      );
    } on FirebaseFunctionsException catch (e) {
      return AdminSwitchResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminSwitchResult(ok: false, message: '$e');
    }
  }

  @override
  Stream<List<StaffPrivilegeRow>> watchStaffMembers({int limit = 40}) {
    return _db
        .collection('users')
        .where('roles', arrayContains: 'staff')
        .limit(limit)
        .snapshots()
        .map((snap) {
      final rows = <StaffPrivilegeRow>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        final roles = (data['roles'] is List)
            ? (data['roles'] as List).map((e) => '$e').toList()
            : const <String>[];
        if (roles.contains('superAdmin')) continue;
        if (!roles.contains('staff')) continue;
        final email = _normalizeEmail('${data['email'] ?? ''}');
        final name = '${data['fullLegalName'] ?? ''}'.trim();
        final stored = parseStoredAdminPrivileges(data['adminPrivileges']);
        final deptId = '${data['staffDepartmentId'] ?? ''}';
        final teamId = '${data['staffTeamId'] ?? ''}';
        final deptLabel = GudGideOrg.departmentLabel(
          deptId,
          fallback: '${data['staffDepartment'] ?? ''}',
        );
        final teamLabel = GudGideOrg.teamLabel(
          deptId,
          teamId,
          fallback: '${data['staffTeam'] ?? ''}',
        );
        rows.add(
          StaffPrivilegeRow(
            uid: doc.id,
            email: email,
            displayName: name.isNotEmpty
                ? name
                : (email.isNotEmpty ? email.split('@').first : doc.id),
            privileges: effectiveAdminPrivileges(
              roles: roles,
              storedPrivileges: stored,
            ),
            roles: roles,
            departmentLabel: deptLabel,
            teamLabel: teamLabel,
          ),
        );
      }
      rows.sort((a, b) => a.email.compareTo(b.email));
      return rows;
    });
  }
}

String _normalizeEmail(String email) => email.trim().toLowerCase();
