import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Staff stream + actions for Firestore `moderationFlags`.
class ModerationFlagsService {
  ModerationFlagsService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Stream<List<StaffModerationFlag>> watchOpen({int limit = 40}) {
    return _db
        .collection('moderationFlags')
        .where('status', isEqualTo: 'open')
        .limit(limit)
        .snapshots()
        .map((snap) {
      final rows = snap.docs.map(StaffModerationFlag.fromDoc).toList();
      rows.sort(
        (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      );
      return rows;
    });
  }

  Future<AdminOpsResult> updateStatus({
    required String flagId,
    required String status,
    String staffNote = '',
  }) async {
    try {
      final response =
          await _functions.httpsCallable('updateModerationFlag').call({
        'flagId': flagId,
        'status': status,
        'staffNote': staffNote,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('updateModerationFlag failed: ${e.code} ${e.message}');
      }
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  Future<AdminOpsResult> reinstateMember({
    required String userId,
    int banStrikes = 0,
    String note = '',
    bool closeOpenFlags = true,
  }) async {
    try {
      final response = await _functions.httpsCallable('reinstateMember').call({
        'userId': userId,
        'banStrikes': banStrikes,
        'note': note,
        'closeOpenFlags': closeOpenFlags,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('reinstateMember failed: ${e.code} ${e.message}');
      }
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  Future<Map<String, dynamic>?> loadUser(String userId) async {
    final snap = await _db.collection('users').doc(userId).get();
    if (!snap.exists) return null;
    return snap.data();
  }
}

class AdminOpsResult {
  const AdminOpsResult({required this.ok, this.message});

  final bool ok;
  final String? message;
}

class StaffModerationFlag {
  const StaffModerationFlag({
    required this.id,
    required this.userId,
    required this.reason,
    required this.text,
    required this.status,
    this.roomId = '',
    this.strikeNumber,
    this.stage,
    this.needsStaffReview = false,
    this.needsSuperAdminReview = false,
    this.assignedToUid = '',
    this.createdAt,
    this.staffNote = '',
  });

  final String id;
  final String userId;
  final String reason;
  final String text;
  final String status;
  final String roomId;
  final int? strikeNumber;
  final String? stage;
  final bool needsStaffReview;
  final bool needsSuperAdminReview;
  final String assignedToUid;
  final DateTime? createdAt;
  final String staffNote;

  factory StaffModerationFlag.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final created = data['createdAt'];
    return StaffModerationFlag(
      id: doc.id,
      userId: '${data['userId'] ?? ''}',
      reason: '${data['reason'] ?? 'flag'}',
      text: '${data['text'] ?? ''}',
      status: '${data['status'] ?? 'open'}',
      roomId: '${data['roomId'] ?? ''}',
      strikeNumber: (data['strikeNumber'] as num?)?.toInt(),
      stage: data['stage']?.toString(),
      needsStaffReview: data['needsStaffReview'] == true,
      needsSuperAdminReview: data['needsSuperAdminReview'] == true,
      assignedToUid: '${data['assignedToUid'] ?? ''}'.trim(),
      createdAt: created is Timestamp ? created.toDate() : null,
      staffNote: '${data['staffNote'] ?? ''}',
    );
  }
}
