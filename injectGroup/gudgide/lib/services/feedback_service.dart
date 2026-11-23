import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/session_state.dart';

/// Feedback / Email operators → staff inbox + team@gudgide.com.
class FeedbackService {
  FeedbackService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  })  : _functionsOrNull = functions,
        _dbOrNull = firestore;

  final FirebaseFunctions? _functionsOrNull;
  final FirebaseFirestore? _dbOrNull;

  FirebaseFunctions get _functions =>
      _functionsOrNull ?? FirebaseFunctions.instance;
  FirebaseFirestore get _db => _dbOrNull ?? FirebaseFirestore.instance;

  /// Matches `FEEDBACK_MAX_SCREENSHOTS` in functions/index.js.
  static const maxScreenshots = 3;

  /// Raw-byte cap per screenshot; the callable rejects ~1.5MB+ (base64 limit).
  static const maxScreenshotBytes = 1500 * 1024;

  /// Writes Firestore feedback and emails team@gudgide.com with full user details.
  Future<FeedbackSubmitResult> submit({
    required SessionState session,
    required String menu,
    required String note,
    String kind = 'feedback',
    String category = 'general',
    List<Uint8List> screenshots = const [],
  }) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      return const FeedbackSubmitResult(ok: false, message: 'Message required');
    }

    session.submitFeedback(menu, trimmed, kind: kind, category: category);

    try {
      final callable = _functions.httpsCallable('submitFeedback');
      final response = await callable.call(<String, dynamic>{
        'menu': menu,
        'note': trimmed,
        'kind': kind,
        'category': category,
        'corridor': session.corridor.name,
        'pathway': session.pathway?.name,
        'readinessStage': session.readinessStage,
        'identityLevel': session.identityLevel,
        if (screenshots.isNotEmpty)
          'screenshots': [
            for (final bytes in screenshots.take(maxScreenshots))
              {'contentType': 'image/jpeg', 'bytesBase64': base64Encode(bytes)},
          ],
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return FeedbackSubmitResult(
        ok: data['ok'] == true,
        feedbackId: data['feedbackId']?.toString(),
        opsReported: data['opsReported'] == true,
        screenshotsSaved: (data['screenshotsSaved'] as num?)?.toInt() ?? 0,
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('submitFeedback failed: ${e.code} ${e.message}');
      }
      return FeedbackSubmitResult(
        ok: false,
        message: e.message ?? e.code,
        localOnly: true,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('submitFeedback failed: $e');
      }
      return const FeedbackSubmitResult(
        ok: false,
        message: 'Could not reach support. Saved on this device only.',
        localOnly: true,
      );
    }
  }

  /// Staff inbox stream (newest first).
  Stream<List<StaffFeedbackEntry>> watchInbox({int limit = 50}) {
    return _db
        .collection('feedback')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(StaffFeedbackEntry.fromDoc)
              .toList(growable: false),
        );
  }

  /// Mark feedback open / reviewed / closed (staff).
  Future<FeedbackStatusResult> markStatus({
    required String feedbackId,
    required String status,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('markFeedbackStatus').call({
        'feedbackId': feedbackId,
        'status': status,
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return FeedbackStatusResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('markFeedbackStatus failed: ${e.code} ${e.message}');
      }
      return FeedbackStatusResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return FeedbackStatusResult(ok: false, message: '$e');
    }
  }
}

class FeedbackStatusResult {
  const FeedbackStatusResult({required this.ok, this.message});

  final bool ok;
  final String? message;
}

class FeedbackSubmitResult {
  const FeedbackSubmitResult({
    required this.ok,
    this.feedbackId,
    this.opsReported = false,
    this.screenshotsSaved = 0,
    this.message,
    this.localOnly = false,
  });

  final bool ok;
  final String? feedbackId;
  final bool opsReported;
  final int screenshotsSaved;
  final String? message;
  final bool localOnly;
}

class StaffFeedbackEntry {
  StaffFeedbackEntry({
    required this.id,
    required this.menu,
    required this.note,
    required this.kind,
    required this.status,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.createdAt,
    this.category = 'general',
    this.categoryLabel = 'General',
    this.userSummary = '',
    this.screenshotUrls = const [],
    this.user = const {},
  });

  final String id;
  final List<String> screenshotUrls;
  final String menu;
  final String note;
  final String kind;
  final String category;
  final String categoryLabel;
  final String status;
  final String userId;
  final String userName;
  final String userEmail;
  final DateTime? createdAt;

  /// Legacy full summary (may include PII). Prefer [briefingFor].
  final String userSummary;

  /// Denormalised ticket user map (ops + contact).
  final Map<String, dynamic> user;

  /// Privilege-aware briefing for inbox rows.
  String briefingFor({required bool canViewPersonalDetails}) {
    return CustomerTicketSummary.fromUserMap(
      user.isNotEmpty ? user : null,
      canViewPersonalDetails: canViewPersonalDetails,
      uid: userId,
    );
  }

  factory StaffFeedbackEntry.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final user = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : <String, dynamic>{};
    final name = (user['fullLegalName'] as String?)?.trim() ?? '';
    final email = (user['email'] as String?)?.trim() ?? '';
    final uid =
        (data['userId'] as String?) ?? (user['uid'] as String?) ?? '';
    final created = data['createdAt'];
    final category = (data['category'] as String?)?.trim().isNotEmpty == true
        ? (data['category'] as String).trim()
        : 'general';
    final categoryLabel =
        (data['categoryLabel'] as String?)?.trim().isNotEmpty == true
            ? (data['categoryLabel'] as String).trim()
            : category;
    return StaffFeedbackEntry(
      id: doc.id,
      menu: (data['menu'] as String?) ?? 'App',
      note: (data['note'] as String?) ?? '',
      kind: (data['kind'] as String?) ?? 'feedback',
      category: category,
      categoryLabel: categoryLabel,
      status: (data['status'] as String?) ?? 'open',
      userId: uid,
      userName: name,
      userEmail: email,
      createdAt: created is Timestamp ? created.toDate() : null,
      userSummary: CustomerTicketSummary.fromUserMap(
        user,
        canViewPersonalDetails: true,
        uid: uid,
      ),
      user: user,
      screenshotUrls: data['screenshots'] is List
          ? (data['screenshots'] as List)
              .whereType<String>()
              .toList(growable: false)
          : const [],
    );
  }
}
