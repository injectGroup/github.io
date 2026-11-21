import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/services/staff_training_service.dart';

/// Snapshot of one staffer's attributed Admin work for Staff ID tiles.
class StaffContributionSnapshot {
  const StaffContributionSnapshot({
    required this.uid,
    required this.roles,
    required this.privileges,
    required this.chatMessages,
    required this.feedbackAttended,
    required this.reviewsClosed,
    required this.knowledge,
    required this.displayName,
    required this.email,
    required this.staffJobTitle,
    required this.staffDepartment,
    this.profilePhotoUrl = '',
  });

  final String uid;
  final List<String> roles;

  /// Null means “staff defaults”; empty means no modules granted.
  final List<String>? privileges;
  final int chatMessages;
  final int feedbackAttended;
  final int reviewsClosed;
  final StaffReadingStats knowledge;
  final String displayName;
  final String email;
  final String staffJobTitle;
  final String staffDepartment;
  final String profilePhotoUrl;

  bool get isSuperAdmin => roles.contains('superAdmin');
  bool get isStaff => isSuperAdmin || roles.contains('staff');

  int get accessModules => effectiveAdminPrivileges(
        roles: roles,
        storedPrivileges: privileges,
      ).length;
}

/// Loads attributed stats for a staff uid (self or super-admin viewing).
class StaffContributionService {
  StaffContributionService({
    FirebaseFirestore? firestore,
    StaffTrainingService? training,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _training = training ?? StaffTrainingService();

  final FirebaseFirestore _db;
  final StaffTrainingService _training;

  Future<StaffContributionSnapshot> load(String uid) async {
    final userSnap = await _db.collection('users').doc(uid).get();
    final data = userSnap.data() ?? const <String, dynamic>{};
    final roles = _stringList(data['roles']);
    final privileges = data.containsKey('adminPrivileges')
        ? _stringList(data['adminPrivileges'])
        : null;
    final email = '${data['email'] ?? ''}';
    final name = '${data['fullLegalName'] ?? ''}'.trim();
    final displayName = name.isNotEmpty
        ? name
        : (email.contains('@') ? email.split('@').first : 'Staff');

    final feedback = await _count(
      _db.collection('feedback').where('reviewedByUid', isEqualTo: uid),
    );
    final flagReviews = await _count(
      _db
          .collection('moderationFlags')
          .where('reviewedByUid', isEqualTo: uid),
    );
    // Why: escalations store the actor under staffDecision.byUid.
    final escReviews = await _count(
      _db
          .collection('escalations')
          .where('staffDecision.byUid', isEqualTo: uid),
    );
    final knowledgeApproved = await _count(
      _db.collection('ragCorpus').where('approvedBy', isEqualTo: uid),
    );

    var chatMessages = 0;
    try {
      final msgSnap = await _db
          .collectionGroup('messages')
          .where('authorId', isEqualTo: uid)
          .limit(100)
          .get();
      chatMessages = msgSnap.docs.length;
    } catch (_) {
      // Why: missing composite index or rules — leave engagement at 0.
      chatMessages = 0;
    }

    Map<String, TutorialProgress> progress = const {};
    try {
      progress = await _training.watchAllProgress(uid).first;
    } catch (_) {
      progress = const {};
    }

    return StaffContributionSnapshot(
      uid: uid,
      roles: roles,
      privileges: privileges,
      chatMessages: chatMessages,
      feedbackAttended: feedback,
      reviewsClosed: flagReviews + escReviews + knowledgeApproved,
      knowledge: StaffTrainingService.readingStats(progress),
      displayName: displayName,
      email: email,
      staffJobTitle: '${data['staffJobTitle'] ?? ''}',
      staffDepartment: '${data['staffDepartment'] ?? ''}',
      profilePhotoUrl: '${data['profilePhotoUrl'] ?? ''}',
    );
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> loadFeedbackWork(
    String uid, {
    int limit = 40,
  }) async {
    final snap = await _db
        .collection('feedback')
        .where('reviewedByUid', isEqualTo: uid)
        .limit(limit)
        .get();
    return snap.docs;
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> loadReviewWork(
    String uid, {
    int limit = 40,
  }) async {
    final flags = await _db
        .collection('moderationFlags')
        .where('reviewedByUid', isEqualTo: uid)
        .limit(limit)
        .get();
    final esc = await _db
        .collection('escalations')
        .where('staffDecision.byUid', isEqualTo: uid)
        .limit(limit)
        .get();
    return [...flags.docs, ...esc.docs];
  }

  Future<Map<String, TutorialProgress>> loadKnowledgeProgress(String uid) {
    return _training.watchAllProgress(uid).first;
  }

  Future<int> _count(Query<Map<String, dynamic>> q) async {
    try {
      final snap = await q.limit(80).get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => '$e').where((s) => s.isNotEmpty).toList();
  }
}

/// Catalog row for knowledge detail UI.
class KnowledgeTutorialStatRow {
  const KnowledgeTutorialStatRow({
    required this.tutorial,
    required this.progress,
    required this.likelihood,
  });

  final StaffTutorial tutorial;
  final TutorialProgress progress;
  final TutorialReadLikelihood likelihood;
}

List<KnowledgeTutorialStatRow> knowledgeTutorialRows(
  Map<String, TutorialProgress> progress,
) {
  return [
    for (final t in StaffKnowledgeCatalog.all)
      KnowledgeTutorialStatRow(
        tutorial: t,
        progress: progress[t.id] ?? const TutorialProgress(),
        likelihood: tutorialReadLikelihood(
          progress: progress[t.id] ?? const TutorialProgress(),
          estimatedMinutes: t.estimatedMinutes,
        ),
      ),
  ];
}
