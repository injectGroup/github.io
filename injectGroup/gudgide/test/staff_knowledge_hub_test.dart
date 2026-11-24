import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/admin_nav_catalog.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/staff_training_catalog.dart';
import 'package:gudgide/services/staff_training_service.dart';

void main() {
  group('StaffKnowledgeCatalog', () {
    test('starts with System tutorials and covers every Admin category', () {
      expect(
        StaffKnowledgeCatalog.categoryOrder.first,
        StaffKnowledgeCategory.systemTutorials,
      );
      expect(StaffKnowledgeCatalog.all, isNotEmpty);
      for (final cat in StaffKnowledgeCatalog.categoryOrder) {
        if (cat == StaffKnowledgeCategory.isoGrounding) {
          expect(
            StaffKnowledgeCatalog.forCategory(cat),
            isNotEmpty,
          );
        } else {
          expect(
            StaffKnowledgeCatalog.forCategory(cat),
            isNotEmpty,
            reason: cat.label,
          );
        }
      }
    });

    test('tutorial ids are unique', () {
      final ids = StaffKnowledgeCatalog.all.map((t) => t.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  group('StaffTrainingCatalog', () {
    test('all-staff session always assigned; safety only with privilege', () {
      final none = StaffTrainingCatalog.sessionsForPrivileges(
        privileges: const [],
        isSuperAdmin: false,
      );
      expect(none.map((s) => s.id), contains('session.system'));
      expect(none.map((s) => s.id), isNot(contains('session.safety')));

      final safety = StaffTrainingCatalog.sessionsForPrivileges(
        privileges: const [AdminPrivilege.safety],
        isSuperAdmin: false,
      );
      expect(safety.map((s) => s.id), contains('session.safety'));

      final superSessions = StaffTrainingCatalog.sessionsForPrivileges(
        privileges: const [],
        isSuperAdmin: true,
      );
      expect(superSessions.length, StaffTrainingCatalog.all.length);
    });

    test('every tutorial id in sessions exists in the knowledge catalog', () {
      for (final session in StaffTrainingCatalog.all) {
        for (final id in session.tutorialIds) {
          expect(
            StaffKnowledgeCatalog.byId(id),
            isNotNull,
            reason: '${session.id} → $id',
          );
        }
      }
    });
  });

  group('AdminNavCatalog', () {
    test('deep-link ids are unique and parseable as admin.*', () {
      final ids = AdminNavCatalog.allIds;
      expect(ids.toSet().length, ids.length);
      for (final id in ids) {
        expect(id.startsWith('admin.'), isTrue);
      }
    });

    test('privilege filter blocks safety without privilege', () {
      final flags = AdminNavCatalog.byId('admin.safety.flags')!;
      expect(
        AdminNavCatalog.canOpen(
          flags,
          privileges: const [AdminPrivilege.dashboard],
          isSuperAdmin: false,
        ),
        isFalse,
      );
      expect(
        AdminNavCatalog.canOpen(
          flags,
          privileges: const [AdminPrivilege.safety],
          isSuperAdmin: false,
        ),
        isTrue,
      );
      expect(
        AdminNavCatalog.canOpen(
          flags,
          privileges: const [],
          isSuperAdmin: true,
        ),
        isTrue,
      );
    });

    test('Organization Team targets remap when flag is off', () {
      final people = AdminNavCatalog.byId('admin.team.people')!;
      expect(
        AdminNavCatalog.canOpen(
          people,
          privileges: const [AdminPrivilege.team],
          isSuperAdmin: true,
          organizationEnabled: false,
        ),
        isFalse,
      );
      final resolved = AdminNavCatalog.resolveDeepLink(
        'admin.team.people',
        privileges: const [AdminPrivilege.team],
        isSuperAdmin: true,
        organizationEnabled: false,
      );
      expect(resolved.link, 'admin.team.departments');
      expect(resolved.notice, isNotNull);

      final priv = AdminNavCatalog.resolveDeepLink(
        'admin.team.privileges',
        privileges: const [AdminPrivilege.team],
        isSuperAdmin: false,
        organizationEnabled: false,
      );
      expect(priv.link, 'admin.team.invites');
      expect(priv.notice, contains('super admin'));
    });
  });

  group('StaffReadingStats', () {
    test('counts completed, reading, and missing', () {
      final progress = <String, TutorialProgress>{
        'sys.console': TutorialProgress(
          openedAt: DateTime.utc(2026, 1, 1),
          completedAt: DateTime.utc(2026, 1, 2),
        ),
        'sys.guide': TutorialProgress(
          openedAt: DateTime.utc(2026, 1, 3),
        ),
      };
      final stats = StaffTrainingService.readingStats(progress);
      expect(stats.totalTutorials, StaffKnowledgeCatalog.all.length);
      expect(stats.completed, 1);
      expect(stats.reading, 1);
      expect(
        stats.missing,
        stats.totalTutorials - stats.completed - stats.reading,
      );
    });
  });

  group('tutorialReadLikelihood', () {
    test('unknown when never opened', () {
      expect(
        tutorialReadLikelihood(
          progress: const TutorialProgress(),
          estimatedMinutes: 5,
        ),
        TutorialReadLikelihood.unknown,
      );
    });

    test('unlikely when marked read with almost no dwell', () {
      expect(
        tutorialReadLikelihood(
          progress: TutorialProgress(
            openedAt: DateTime.utc(2026, 1, 1),
            markedRead: true,
            activeSeconds: 3,
          ),
          estimatedMinutes: 5,
        ),
        TutorialReadLikelihood.unlikely,
      );
    });

    test('likely when dwell meets threshold and marked read', () {
      expect(
        tutorialReadLikelihood(
          progress: TutorialProgress(
            openedAt: DateTime.utc(2026, 1, 1),
            markedRead: true,
            activeSeconds: 150,
          ),
          estimatedMinutes: 5,
        ),
        TutorialReadLikelihood.likely,
      );
    });
  });
}
