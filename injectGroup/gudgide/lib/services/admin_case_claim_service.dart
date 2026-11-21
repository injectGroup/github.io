import 'package:cloud_functions/cloud_functions.dart';

/// Claim / unclaim Safety and feedback cases (assignedToUid).
class AdminCaseClaimService {
  AdminCaseClaimService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<({bool ok, String? message})> claim({
    required String collection,
    required String caseId,
    bool claim = true,
  }) async {
    try {
      final result = await _functions.httpsCallable('claimAdminCase').call({
        'collection': collection,
        'caseId': caseId,
        'claim': claim,
      });
      final data = Map<String, dynamic>.from(result.data as Map? ?? {});
      if (data['ok'] == true) return (ok: true, message: null);
      return (ok: false, message: 'Claim failed');
    } on FirebaseFunctionsException catch (e) {
      return (ok: false, message: e.message ?? e.code);
    } catch (e) {
      return (ok: false, message: '$e');
    }
  }
}
