import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/moderation_flags_service.dart';

/// SuperAdmin ops tools surfaced on the Admin Overview tab.
class OpsAdminService {
  OpsAdminService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<AdminOpsResult> grantPlan({
    required String userId,
    required String tier,
    int? days,
  }) async {
    try {
      final payload = <String, dynamic>{
        'userId': userId,
        'tier': tier,
        'days': ?days,
      };
      final response =
          await _functions.httpsCallable('grantMemberPlan').call(payload);
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('grantMemberPlan failed: ${e.code} ${e.message}');
      }
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  Future<AdminOpsResult> smokeRegistrationEmail({String? to}) async {
    try {
      final response = await _functions
          .httpsCallable('smokeTestRegistrationEmail')
          .call(<String, dynamic>{
        if (to != null && to.trim().isNotEmpty) 'to': to.trim(),
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(
        ok: data['ok'] == true,
        message: data['to']?.toString(),
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('smokeTestRegistrationEmail failed: ${e.code} ${e.message}');
      }
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  Future<AdminOpsResult> markDeletionContacted({
    required String requestId,
    String note = '',
    bool identityVerified = false,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('markDeletionContacted').call({
        'requestId': requestId,
        'note': note,
        'identityVerified': identityVerified,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  /// Drop from Admin queue; scheduled hard erase still runs when due.
  Future<AdminOpsResult> dismissDeletionRequest({
    required String requestId,
    String note = '',
    bool identityVerified = false,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('dismissDeletionRequest').call({
        'requestId': requestId,
        'note': note,
        'identityVerified': identityVerified,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  /// Cancel soft-delete after staff convinced the member to stay.
  Future<AdminOpsResult> cancelDeletionConvincedToStay({
    required String requestId,
    required String uid,
    String note = '',
    bool identityVerified = false,
  }) async {
    try {
      final response = await _functions
          .httpsCallable('cancelDeletionConvincedToStay')
          .call({
        'requestId': requestId,
        'uid': uid,
        'note': note,
        'identityVerified': identityVerified,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  /// Immediate hard anonymization — skips the 30-day grace window.
  Future<AdminOpsResult> eraseAccountNow({
    required String uid,
    required String reason,
    bool identityVerified = false,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('adminEraseAccountNow').call({
        'uid': uid,
        'reason': reason,
        'confirmPhrase': 'ERASE NOW',
        'identityVerified': identityVerified,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(
        ok: data['ok'] == true,
        message: data['requestId']?.toString(),
      );
    } on FirebaseFunctionsException catch (e) {
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }
}
