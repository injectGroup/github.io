import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/strike_policy.dart';

/// Reports a community-rule violation to the server, which owns the strike.
abstract class ModerationClient {
  /// Returns the strike outcome, or null when the server did not flag the
  /// message or could not be reached (callers then show a neutral notice).
  Future<StrikeResult?> reportViolation({
    required String text,
    required String roomId,
  });
}

/// Production client calling Cloud Function `moderateMessage`.
class CallableModerationClient implements ModerationClient {
  CallableModerationClient({FirebaseFunctions? functions})
      : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  // Why: resolved lazily so widgets that never moderate (and tests without
  // Firebase) do not touch FirebaseFunctions.instance.
  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  @override
  Future<StrikeResult?> reportViolation({
    required String text,
    required String roomId,
  }) async {
    try {
      final callable = _functions.httpsCallable('moderateMessage');
      final result = await callable.call(<String, dynamic>{
        'text': text,
        'roomId': roomId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final strike = data['strike'];
      if (strike is! Map) return null;
      return StrikeResult.fromMap(Map<String, dynamic>.from(strike));
    } on FirebaseFunctionsException catch (e) {
      debugPrint('moderateMessage_failed: ${e.code} ${e.message}');
      return null;
    } catch (e) {
      debugPrint('moderateMessage_failed: $e');
      return null;
    }
  }
}
