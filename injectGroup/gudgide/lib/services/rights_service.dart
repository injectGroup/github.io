import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Member + staff callables for the rights desk.
class RightsService {
  RightsService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<RightsResult> createRequest({
    required String type,
    String detail = '',
    bool secondaryConfirm = false,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('createRightsRequest').call({
        'type': type,
        'detail': detail,
        'secondaryConfirm': secondaryConfirm,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return RightsResult(
        ok: true,
        requestId: data['requestId']?.toString(),
        message: data['dueAt']?.toString(),
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('createRightsRequest failed: ${e.code} ${e.message}');
      }
      return RightsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return RightsResult(ok: false, message: '$e');
    }
  }

  Future<RightsResult> fulfilExport({required String requestId}) async {
    try {
      final response =
          await _functions.httpsCallable('fulfilRightsExport').call({
        'requestId': requestId,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return RightsResult(
        ok: data['ok'] == true,
        message: data['downloadUrl']?.toString(),
        requestId: requestId,
      );
    } on FirebaseFunctionsException catch (e) {
      return RightsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return RightsResult(ok: false, message: '$e');
    }
  }

  Future<RightsResult> updateRequest({
    required String requestId,
    String? status,
    String? staffNote,
    bool? legalHold,
    int? extendMonths,
    String? refuseReason,
    String? art19RecipientId,
    String? art19Status,
    String? art19Note,
  }) async {
    try {
      final payload = <String, dynamic>{
        'requestId': requestId,
        if (status != null) 'status': status,
        if (staffNote != null) 'staffNote': staffNote,
        if (legalHold != null) 'legalHold': legalHold,
        if (extendMonths != null) 'extendMonths': extendMonths,
        if (refuseReason != null) 'refuseReason': refuseReason,
        if (art19RecipientId != null) 'art19RecipientId': art19RecipientId,
        if (art19Status != null) 'art19Status': art19Status,
        if (art19Note != null) 'art19Note': art19Note,
      };
      final response =
          await _functions.httpsCallable('updateRightsRequest').call(payload);
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return RightsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      return RightsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return RightsResult(ok: false, message: '$e');
    }
  }
}

class RightsResult {
  const RightsResult({
    required this.ok,
    this.message,
    this.requestId,
  });

  final bool ok;
  final String? message;
  final String? requestId;
}
