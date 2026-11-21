import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Client for Admin device sessions + nicknamed factors (Functions-owned).
class AdminSecurityService {
  AdminSecurityService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;
  static const _deviceKey = 'admin_trusted_device_id';

  Future<String> localDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceKey);
    if (id == null || id.length < 8) {
      id = const Uuid().v4().replaceAll('-', '');
      await prefs.setString(_deviceKey, id);
    }
    return id;
  }

  Future<AdminSecurityState> loadState() async {
    final result = await _functions.httpsCallable('getAdminSecurityState').call();
    return AdminSecurityState.fromMap(
      Map<String, dynamic>.from(result.data as Map),
    );
  }

  Future<TouchAdminSessionResult> touchSession({
    String? nickname,
    String? reason,
  }) async {
    final deviceId = await localDeviceId();
    try {
      final result = await _functions.httpsCallable('touchAdminSession').call({
        'deviceId': deviceId,
        if (nickname != null && nickname.trim().isNotEmpty)
          'nickname': nickname.trim(),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'userAgent': kIsWeb ? 'flutter-web' : defaultTargetPlatform.name,
        if (reason != null) 'reason': reason,
      });
      return TouchAdminSessionResult.fromMap(
        Map<String, dynamic>.from(result.data as Map),
      );
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'invalid-argument' &&
          (e.message ?? '').toLowerCase().contains('nickname')) {
        return TouchAdminSessionResult(
          ok: false,
          needsNickname: true,
          message: e.message,
        );
      }
      if ((e.message ?? '').contains('DEVICE_LIMIT')) {
        return TouchAdminSessionResult(
          ok: false,
          needsApproval: true,
          message: e.message,
        );
      }
      rethrow;
    }
  }

  Future<void> renameFactor({
    required String factorKey,
    required String nickname,
    required String kind,
    String? deviceLabel,
  }) async {
    await _functions.httpsCallable('renameAdminFactor').call({
      'factorKey': factorKey,
      'nickname': nickname,
      'kind': kind,
      if (deviceLabel != null) 'deviceLabel': deviceLabel,
    });
  }

  Future<void> renameDevice({
    required String deviceId,
    required String nickname,
  }) async {
    await _functions.httpsCallable('renameAdminDevice').call({
      'deviceId': deviceId,
      'nickname': nickname,
    });
  }

  Future<void> revokeDevice(String deviceId) async {
    await _functions.httpsCallable('revokeAdminDevice').call({
      'deviceId': deviceId,
    });
  }

  Future<void> resolveApproval({
    required String approvalId,
    required bool approve,
  }) async {
    await _functions.httpsCallable('approveAdminSession').call({
      'approvalId': approvalId,
      'approve': approve,
    });
  }

  Future<void> recordPasskey({
    required String credentialId,
    required String nickname,
    String? deviceLabel,
  }) async {
    await _functions.httpsCallable('recordStaffPasskeyPreference').call({
      'credentialId': credentialId,
      'nickname': nickname,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      if (deviceLabel != null) 'deviceLabel': deviceLabel,
    });
  }
}

class AdminSecurityState {
  const AdminSecurityState({
    required this.isSuperAdmin,
    required this.maxDevices,
    required this.policyLabel,
    required this.mfaFactorCount,
    required this.backupCodesRemaining,
    required this.backupCodesTotal,
    required this.factors,
    required this.passkeys,
    required this.devices,
    required this.sessions,
    required this.pendingApprovals,
  });

  final bool isSuperAdmin;
  final int maxDevices;
  final String policyLabel;
  final int mfaFactorCount;
  final int backupCodesRemaining;
  final int backupCodesTotal;
  final List<AdminFactorRow> factors;
  final List<AdminPasskeyRow> passkeys;
  final List<AdminDeviceRow> devices;
  final List<AdminSessionRow> sessions;
  final List<AdminApprovalRow> pendingApprovals;

  bool get isProtected => mfaFactorCount > 0 || passkeys.isNotEmpty;
  bool get hasBackupCodes => backupCodesTotal > 0;

  factory AdminSecurityState.fromMap(Map<String, dynamic> raw) {
    final policy = Map<String, dynamic>.from(raw['policy'] as Map? ?? {});
    return AdminSecurityState(
      isSuperAdmin: policy['isSuperAdmin'] == true,
      maxDevices: (policy['maxDevices'] as num?)?.toInt() ?? 2,
      policyLabel: '${policy['label'] ?? ''}',
      mfaFactorCount: (raw['mfaFactorCount'] as num?)?.toInt() ?? 0,
      backupCodesRemaining:
          (raw['backupCodesRemaining'] as num?)?.toInt() ?? 0,
      backupCodesTotal: (raw['backupCodesTotal'] as num?)?.toInt() ?? 0,
      factors: _list(raw['factors'], AdminFactorRow.fromMap),
      passkeys: _list(raw['passkeys'], AdminPasskeyRow.fromMap),
      devices: _list(raw['devices'], AdminDeviceRow.fromMap),
      sessions: _list(raw['sessions'], AdminSessionRow.fromMap),
      pendingApprovals: _list(raw['pendingApprovals'], AdminApprovalRow.fromMap),
    );
  }

  static List<T> _list<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) parse,
  ) {
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map) parse(Map<String, dynamic>.from(e)),
    ];
  }
}

class AdminFactorRow {
  const AdminFactorRow({
    required this.uid,
    required this.factorId,
    required this.displayName,
    this.nickname,
    required this.kind,
    this.enrolledAt,
    this.deviceLabel,
    this.lastUsedAt,
  });

  final String uid;
  final String factorId;
  final String displayName;
  final String? nickname;
  final String kind;
  final String? enrolledAt;
  final String? deviceLabel;
  final String? lastUsedAt;

  String get label =>
      (nickname?.trim().isNotEmpty == true) ? nickname!.trim() : displayName;

  factory AdminFactorRow.fromMap(Map<String, dynamic> m) => AdminFactorRow(
        uid: '${m['uid'] ?? ''}',
        factorId: '${m['factorId'] ?? 'totp'}',
        displayName: '${m['displayName'] ?? 'Authenticator'}',
        nickname: m['nickname']?.toString(),
        kind: '${m['kind'] ?? 'totp'}',
        enrolledAt: m['enrolledAt']?.toString(),
        deviceLabel: m['deviceLabel']?.toString(),
        lastUsedAt: m['lastUsedAt']?.toString(),
      );
}

class AdminPasskeyRow {
  const AdminPasskeyRow({
    required this.credentialId,
    required this.nickname,
    required this.platform,
    this.enrolledAt,
    this.lastUsedAt,
    this.deviceLabel,
  });

  final String credentialId;
  final String nickname;
  final String platform;
  final String? enrolledAt;
  final String? lastUsedAt;
  final String? deviceLabel;

  factory AdminPasskeyRow.fromMap(Map<String, dynamic> m) => AdminPasskeyRow(
        credentialId: '${m['credentialId'] ?? ''}',
        nickname: '${m['nickname'] ?? 'Passkey'}',
        platform: '${m['platform'] ?? 'web'}',
        enrolledAt: m['enrolledAt']?.toString(),
        lastUsedAt: m['lastUsedAt']?.toString(),
        deviceLabel: m['deviceLabel']?.toString(),
      );
}

class AdminDeviceRow {
  const AdminDeviceRow({
    required this.id,
    required this.nickname,
    required this.platform,
    required this.trusted,
    this.createdAt,
    this.lastSeenAt,
    this.userAgent,
    this.kind,
  });

  final String id;
  final String nickname;
  final String platform;
  final bool trusted;
  final String? createdAt;
  final String? lastSeenAt;
  final String? userAgent;
  final String? kind;

  factory AdminDeviceRow.fromMap(Map<String, dynamic> m) => AdminDeviceRow(
        id: '${m['id'] ?? ''}',
        nickname: '${m['nickname'] ?? 'Device'}',
        platform: '${m['platform'] ?? 'unknown'}',
        trusted: m['trusted'] != false,
        createdAt: m['createdAt']?.toString(),
        lastSeenAt: m['lastSeenAt']?.toString(),
        userAgent: m['userAgent']?.toString(),
        kind: m['kind']?.toString(),
      );
}

class AdminSessionRow {
  const AdminSessionRow({
    required this.id,
    this.deviceId,
    this.createdAt,
    this.lastSeenAt,
  });

  final String id;
  final String? deviceId;
  final String? createdAt;
  final String? lastSeenAt;

  factory AdminSessionRow.fromMap(Map<String, dynamic> m) => AdminSessionRow(
        id: '${m['id'] ?? ''}',
        deviceId: m['deviceId']?.toString(),
        createdAt: m['createdAt']?.toString(),
        lastSeenAt: m['lastSeenAt']?.toString(),
      );
}

class AdminApprovalRow {
  const AdminApprovalRow({
    required this.id,
    required this.status,
    this.deviceId,
    this.nickname,
    this.platform,
    this.createdAt,
    this.reason,
  });

  final String id;
  final String status;
  final String? deviceId;
  final String? nickname;
  final String? platform;
  final String? createdAt;
  final String? reason;

  factory AdminApprovalRow.fromMap(Map<String, dynamic> m) => AdminApprovalRow(
        id: '${m['id'] ?? ''}',
        status: '${m['status'] ?? 'pending'}',
        deviceId: m['deviceId']?.toString(),
        nickname: m['nickname']?.toString(),
        platform: m['platform']?.toString(),
        createdAt: m['createdAt']?.toString(),
        reason: m['reason']?.toString(),
      );
}

class TouchAdminSessionResult {
  const TouchAdminSessionResult({
    required this.ok,
    this.needsNickname = false,
    this.needsApproval = false,
    this.replacedOthers = false,
    this.deviceId,
    this.sessionId,
    this.approvalId,
    this.message,
  });

  final bool ok;
  final bool needsNickname;
  final bool needsApproval;
  final bool replacedOthers;
  final String? deviceId;
  final String? sessionId;
  final String? approvalId;
  final String? message;

  factory TouchAdminSessionResult.fromMap(Map<String, dynamic> m) =>
      TouchAdminSessionResult(
        ok: m['ok'] == true,
        needsNickname: m['needsNickname'] == true,
        needsApproval: m['needsApproval'] == true,
        replacedOthers: m['replacedOthers'] == true,
        deviceId: m['deviceId']?.toString(),
        sessionId: m['sessionId']?.toString(),
        approvalId: m['approvalId']?.toString(),
        message: m['message']?.toString(),
      );
}
