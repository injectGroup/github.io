import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/partner_pipeline.dart';
import 'package:gudgide/services/partner_service.dart';

void main() {
  group('PartnerPipeline', () {
    test('staff are never offered activate, pause or end', () {
      for (final from in PartnerPipeline.statuses) {
        final offered = PartnerPipeline.nextStatuses(from, isSuperAdmin: false);
        expect(
          offered.where(PartnerPipeline.superAdminOnly.contains),
          isEmpty,
          reason: 'staff from $from',
        );
      }
    });

    test('a super admin can activate from agreed and pause or end when live', () {
      expect(
        PartnerPipeline.nextStatuses('agreed', isSuperAdmin: true),
        containsAll(['integrating', 'active', 'declined']),
      );
      expect(
        PartnerPipeline.nextStatuses('active', isSuperAdmin: true),
        ['paused', 'ended'],
      );
      expect(PartnerPipeline.nextStatuses('active', isSuperAdmin: false), isEmpty);
    });

    test('staff can negotiate and reopen a declined partner', () {
      expect(
        PartnerPipeline.nextStatuses('negotiating', isSuperAdmin: false),
        ['agreed', 'declined'],
      );
      expect(
        PartnerPipeline.nextStatuses('declined', isSuperAdmin: false),
        ['prospect'],
      );
    });

    test('ended is terminal and unknown statuses offer nothing', () {
      expect(PartnerPipeline.nextStatuses('ended', isSuperAdmin: true), isEmpty);
      expect(PartnerPipeline.nextStatuses('???', isSuperAdmin: true), isEmpty);
    });

    test('only partners and listed resources can go live or be mailed', () {
      expect(PartnerPipeline.canGoLive('partner'), isTrue);
      expect(PartnerPipeline.canGoLive('listed_resource'), isTrue);
      expect(PartnerPipeline.canGoLive('competitor'), isFalse);
      expect(PartnerPipeline.canGoLive('context'), isFalse);
      expect(PartnerPipeline.canSendRequest('prospect', 'partner'), isTrue);
      expect(PartnerPipeline.canSendRequest('active', 'partner'), isFalse);
      expect(PartnerPipeline.canSendRequest('prospect', 'competitor'), isFalse);
    });
  });

  group('Partner.fromMap', () {
    test('reads server timestamps, ISO dates and the stored checklist', () {
      final p = Partner.fromMap('gateway', {
        'name': 'Gateway',
        'status': 'agreed',
        'category': 'immigration_adviser',
        'nextActionAt': Timestamp.fromDate(DateTime.utc(2026, 12, 1)),
        'agreement': {'type': 'mou', 'signedAt': '2026-10-01T00:00:00.000Z'},
        'compliance': {
          'regulator': 'OISC',
          'regulatorNumber': 'F1',
          'verifiedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 1)),
        },
        'integration': {
          'mode': 'api',
          'apiHosts': ['api.gateway.example'],
          'apiStatus': 'ok',
        },
        'aiAccess': {'citeDomains': ['gateway.example'], 'mayPushRules': true},
        'publicProfile': {'enabled': true, 'blurb': 'Visa help'},
        'contacts': [
          {'name': 'Ada', 'email': 'ada@gateway.example'},
        ],
        'activationChecklist': [
          {'key': 'contact', 'label': 'Contact', 'ok': true},
          {'key': 'dataVerified', 'label': 'Verified', 'ok': false},
        ],
      });
      expect(p.nextActionAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 1)), isTrue);
      expect(p.agreementSignedAt!.isAtSameMomentAs(DateTime.utc(2026, 10, 1)), isTrue);
      expect(p.regulator, 'OISC');
      expect(p.complianceVerifiedAt, isNotNull);
      expect(p.apiHosts, ['api.gateway.example']);
      expect(p.mayPushRules, isTrue);
      expect(p.publicEnabled, isTrue);
      expect(p.contacts.single.email, 'ada@gateway.example');
      expect(p.checklist.where((c) => !c.ok).map((c) => c.key), ['dataVerified']);
    });

    test('a bare record gets safe defaults', () {
      final p = Partner.fromMap('x', {});
      expect(p.name, 'x');
      expect(p.status, 'prospect');
      expect(p.relationship, 'partner');
      expect(p.integrationMode, 'none');
      expect(p.publicEnabled, isFalse);
      expect(p.mayPushRules, isFalse);
      expect(p.checklist, isEmpty);
      expect(p.isLive, isFalse);
    });

    test('an overdue follow-up flags only partners still being worked', () {
      final past = Timestamp.fromDate(DateTime.utc(2026, 1, 1));
      final now = DateTime.utc(2026, 6, 1);
      expect(
        Partner.fromMap('a', {'status': 'negotiating', 'nextActionAt': past})
            .nextActionOverdue(now),
        isTrue,
      );
      for (final done in ['active', 'ended', 'declined']) {
        expect(
          Partner.fromMap('a', {'status': done, 'nextActionAt': past})
              .nextActionOverdue(now),
          isFalse,
          reason: done,
        );
      }
    });

    test('activity rows keep the move from and to', () {
      final a = PartnerActivity.fromMap('1', {
        'type': 'status_change',
        'from': 'prospect',
        'to': 'contacted',
        'text': 'Emailed',
      });
      expect([a.from, a.to, a.text], ['prospect', 'contacted', 'Emailed']);
    });
  });
}
