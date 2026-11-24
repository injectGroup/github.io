import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Staff CRUD for shared diaspora Lounge briefs (App Store gate v1).
///
/// Docs: docs/design/diaspora-lounge-briefs.md
class DiasporaBriefService {
  DiasporaBriefService({
    FirebaseFunctions? functions,
    FirebaseFirestore? firestore,
  }) : _functions = functions ?? FirebaseFunctions.instance,
       _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  Stream<List<DiasporaBrief>> watchBriefs({int limit = 40}) {
    return _db
        .collection('diasporaBriefings')
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => DiasporaBrief.fromDoc(d))
              .toList(growable: false),
        );
  }

  Future<DiasporaBriefActionResult> upsert({
    String? contentId,
    required String title,
    required String body,
    String whyItMatters = '',
    String discussionPrompt = '',
    List<String> tags = const [],
    List<DiasporaBriefCitation> citations = const [],
    DateTime? scheduledFor,
    bool notLegalAdvice = true,
    bool clearSchedule = false,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (contentId != null && contentId.isNotEmpty) 'contentId': contentId,
        'title': title,
        'body': body,
        'whyItMatters': whyItMatters,
        'discussionPrompt': discussionPrompt,
        'tags': tags,
        'citations': [
          for (final c in citations) {'title': c.title, 'url': c.url},
        ],
        'notLegalAdvice': notLegalAdvice,
        if (scheduledFor != null)
          'scheduledFor': scheduledFor.toUtc().toIso8601String(),
        if (clearSchedule) 'clearSchedule': true,
      };
      final response = await _functions
          .httpsCallable('upsertDiasporaBrief')
          .call(payload);
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return DiasporaBriefActionResult(
        ok: data['ok'] == true,
        contentId: data['contentId']?.toString(),
        message: data['ok'] == true ? 'Draft saved.' : 'Could not save draft.',
      );
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('upsertDiasporaBrief failed: ${e.code} ${e.message}');
      }
      return DiasporaBriefActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('upsertDiasporaBrief failed: $e');
      return const DiasporaBriefActionResult(
        ok: false,
        message: 'Could not save draft. Try again.',
      );
    }
  }

  Future<DiasporaBriefActionResult> approve(String contentId) async {
    try {
      final response = await _functions
          .httpsCallable('approveDiasporaBrief')
          .call(<String, dynamic>{'contentId': contentId});
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      final scheduled = data['scheduledFor']?.toString();
      final okMessage = scheduled != null && scheduled.isNotEmpty
          ? 'Approved — AI will publish at $scheduled.'
          : 'Approved — will publish at the scheduled time.';
      return DiasporaBriefActionResult(
        ok: data['ok'] == true,
        contentId: contentId,
        message: data['ok'] == true ? okMessage : 'Could not approve.',
      );
    } on FirebaseFunctionsException catch (e) {
      return DiasporaBriefActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return const DiasporaBriefActionResult(
        ok: false,
        message: 'Could not approve. Try again.',
      );
    }
  }

  Future<DiasporaBriefActionResult> dismiss(String contentId) async {
    try {
      final response = await _functions
          .httpsCallable('rejectDiasporaBriefDraft')
          .call(<String, dynamic>{'contentId': contentId});
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return DiasporaBriefActionResult(
        ok: data['ok'] == true,
        contentId: contentId,
        message: data['ok'] == true
            ? 'Dismissed — will not publish.'
            : 'Could not dismiss.',
      );
    } on FirebaseFunctionsException catch (e) {
      return DiasporaBriefActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return const DiasporaBriefActionResult(
        ok: false,
        message: 'Could not dismiss. Try again.',
      );
    }
  }

  /// Staff: trigger AI channel watch now (cooldown enforced server-side).
  Future<DiasporaBriefActionResult> watchNow() async {
    try {
      final response = await _functions
          .httpsCallable('runDiasporaBriefWatchNow')
          .call(<String, dynamic>{});
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      final drafts = data['drafts'];
      final n = drafts is num ? drafts.toInt() : 0;
      return DiasporaBriefActionResult(
        ok: data['ok'] == true,
        message: data['ok'] == true
            ? (n == 0
                ? 'Watch finished — no new drafts.'
                : 'Watch finished — $n new draft${n == 1 ? '' : 's'}.')
            : 'Watch failed.',
      );
    } on FirebaseFunctionsException catch (e) {
      return DiasporaBriefActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return const DiasporaBriefActionResult(
        ok: false,
        message: 'Could not run watch. Try again.',
      );
    }
  }

  Future<DiasporaBriefActionResult> withdraw(String contentId) async {
    try {
      final response = await _functions
          .httpsCallable('withdrawDiasporaBrief')
          .call(<String, dynamic>{'contentId': contentId});
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return DiasporaBriefActionResult(
        ok: data['ok'] == true,
        contentId: contentId,
        message: data['ok'] == true
            ? 'Withdrawn — Lounge copies hidden.'
            : 'Could not withdraw.',
      );
    } on FirebaseFunctionsException catch (e) {
      return DiasporaBriefActionResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return const DiasporaBriefActionResult(
        ok: false,
        message: 'Could not withdraw. Try again.',
      );
    }
  }
}

class DiasporaBriefActionResult {
  const DiasporaBriefActionResult({
    required this.ok,
    this.message,
    this.contentId,
  });

  final bool ok;
  final String? message;
  final String? contentId;
}

class DiasporaBriefCitation {
  const DiasporaBriefCitation({required this.title, required this.url});

  final String title;
  final String url;
}

class DiasporaBrief {
  const DiasporaBrief({
    required this.id,
    required this.title,
    required this.body,
    required this.status,
    this.whyItMatters = '',
    this.discussionPrompt = '',
    this.tags = const [],
    this.citations = const [],
    this.scheduledFor,
    this.proposedScheduledFor,
    this.origin = 'staff',
    this.channelId = '',
    this.primaryUrl = '',
    this.notLegalAdvice = true,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String body;
  final String status;
  final String whyItMatters;
  final String discussionPrompt;
  final List<String> tags;
  final List<DiasporaBriefCitation> citations;
  final DateTime? scheduledFor;
  final DateTime? proposedScheduledFor;
  final String origin;
  final String channelId;
  final String primaryUrl;
  final bool notLegalAdvice;
  final DateTime? updatedAt;

  bool get isDraft => status == 'draft';
  bool get isApproved => status == 'approved';
  bool get isPublished => status == 'published';
  bool get isWithdrawn => status == 'withdrawn';
  bool get isDismissed => status == 'dismissed';
  bool get isAiOrigin => origin == 'ai_watch';

  factory DiasporaBrief.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    final cites = <DiasporaBriefCitation>[];
    final rawCites = d['citations'];
    if (rawCites is List) {
      for (final c in rawCites) {
        if (c is! Map) continue;
        final url = c['url']?.toString() ?? '';
        if (url.isEmpty) continue;
        cites.add(
          DiasporaBriefCitation(
            title: c['title']?.toString() ?? 'Source',
            url: url,
          ),
        );
      }
    }
    final tags = <String>[];
    final rawTags = d['tags'];
    if (rawTags is List) {
      for (final t in rawTags) {
        final tag = t?.toString().trim() ?? '';
        if (tag.isNotEmpty) tags.add(tag);
      }
    }
    DateTime? scheduled;
    final s = d['scheduledFor'];
    if (s is Timestamp) scheduled = s.toDate();
    DateTime? proposed;
    final p = d['proposedScheduledFor'];
    if (p is Timestamp) proposed = p.toDate();
    DateTime? updated;
    final u = d['updatedAt'];
    if (u is Timestamp) updated = u.toDate();
    return DiasporaBrief(
      id: doc.id,
      title: d['title']?.toString() ?? '',
      body: d['body']?.toString() ?? '',
      status: d['status']?.toString() ?? 'draft',
      whyItMatters: d['whyItMatters']?.toString() ?? '',
      discussionPrompt: d['discussionPrompt']?.toString() ?? '',
      tags: tags,
      citations: cites,
      scheduledFor: scheduled,
      proposedScheduledFor: proposed,
      origin: d['origin']?.toString() ?? 'staff',
      channelId: d['channelId']?.toString() ?? '',
      primaryUrl: d['primaryUrl']?.toString() ?? '',
      notLegalAdvice: d['notLegalAdvice'] != false,
      updatedAt: updated,
    );
  }
}
