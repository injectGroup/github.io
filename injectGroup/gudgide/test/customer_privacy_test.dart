import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';

void main() {
  group('customerCanViewPersonalDetails', () {
    test('superAdmin always; staff needs contact or identity privilege', () {
      expect(customerCanViewPersonalDetails(['superAdmin']), isTrue);
      expect(customerCanViewPersonalDetails(['staff']), isFalse);
      expect(customerCanViewPersonalDetails(['staff', 'partner']), isFalse);
      expect(customerCanViewPersonalDetails([]), isFalse);
      expect(
        customerCanViewPersonalDetails(
          ['staff'],
          privileges: const [AdminPrivilege.customerContactPii],
        ),
        isTrue,
      );
      expect(
        customerCanViewContactDetails(
          ['staff'],
          privileges: const [AdminPrivilege.customerContactPii],
        ),
        isTrue,
      );
      expect(
        customerCanViewIdentityDetails(
          ['staff'],
          privileges: const [AdminPrivilege.customerContactPii],
        ),
        isFalse,
      );
    });
  });

  group('CustomerDisplay', () {
    test('ops title never shows legal name, email, or opaque machine id', () {
      final title = CustomerDisplay.title(
        canViewPersonalDetails: false,
        uid: 'abc123uid',
        fullLegalName: 'Ada Lovelace',
        email: 'ada@gudgide.com',
        planTier: 'plus',
        corridor: 'uk',
        pathway: 'study',
      );
      expect(title, 'Plus · UK · study');
      expect(title.contains('Ada'), isFalse);
      expect(title.contains('@'), isFalse);
      expect(title.contains('M-'), isFalse);
      expect(title.toLowerCase().contains('customer'), isFalse);
    });

    test('super admin title prefers legal name', () {
      expect(
        CustomerDisplay.title(
          canViewPersonalDetails: true,
          uid: 'abc123uid',
          fullLegalName: 'Ada Lovelace',
          email: 'ada@gudgide.com',
        ),
        'Ada Lovelace',
      );
    });

    test('privileged empty name falls back to email then Member', () {
      expect(
        CustomerDisplay.title(
          canViewPersonalDetails: true,
          uid: 'abc123uid',
          email: 'ada@gudgide.com',
        ),
        'ada@gudgide.com',
      );
      expect(
        CustomerDisplay.title(
          canViewPersonalDetails: true,
          uid: 'abc123uid',
        ),
        'Member',
      );
    });

    test('staff subtitle never includes email or opaque code', () {
      final sub = CustomerDisplay.subtitle(
        canViewPersonalDetails: false,
        uid: 'abc123uid',
        email: 'ada@gudgide.com',
        planTier: 'plus',
        corridor: 'uk',
        emailVerified: true,
      );
      expect(sub.contains('@'), isFalse);
      expect(sub.contains('M-'), isFalse);
      expect(sub.contains('Plus'), isTrue);
      expect(sub.contains('UK'), isTrue);
      expect(sub.contains('email verified'), isTrue);
    });

    test('personal fields gated by contact vs identity', () {
      expect(
        CustomerDisplay.mayShow(
          CustomerPersonalField.email,
          canViewContact: false,
          canViewIdentity: false,
        ),
        isFalse,
      );
      expect(
        CustomerDisplay.mayShow(
          CustomerPersonalField.email,
          canViewContact: true,
          canViewIdentity: false,
        ),
        isTrue,
      );
      expect(
        CustomerDisplay.mayShow(
          CustomerIdentityField.passportNumber,
          canViewContact: true,
          canViewIdentity: false,
        ),
        isFalse,
      );
      expect(
        CustomerDisplay.mayShow(
          CustomerOpsField.planTier,
          canViewContact: false,
          canViewIdentity: false,
        ),
        isTrue,
      );
    });
  });

  group('AdminFocus customers deep links', () {
    test('parses customers module', () {
      final t = AdminFocus.parseDeepLink('admin.dashboard.customers');
      expect(t?.tab, AdminConsoleTab.dashboard);
      expect(t?.module, 'customers');
      expect(t?.customerUid, isNull);
    });

    test('parses customers + uid', () {
      final t = AdminFocus.parseDeepLink('admin.dashboard.customers.uid42');
      expect(t?.module, 'customers');
      expect(t?.customerUid, 'uid42');
    });

    test('parses shorthand admin.customer.<uid>', () {
      final t = AdminFocus.parseDeepLink('admin.customer.uid99');
      expect(t?.tab, AdminConsoleTab.dashboard);
      expect(t?.module, 'customers');
      expect(t?.customerUid, 'uid99');
    });
  });

  test('opaque code is stable and short', () {
    final a = customerOpaqueCode('same-uid');
    final b = customerOpaqueCode('same-uid');
    expect(a, b);
    expect(a, matches(RegExp(r'^M-[0-9A-Z]{4}$')));
  });

  group('CustomerTicketSummary', () {
    final user = <String, dynamic>{
      'uid': 'abc123uid',
      'opaqueCode': 'M-TEST',
      'fullLegalName': 'Ada Lovelace',
      'email': 'ada@gudgide.com',
      'phone': '+447700900123',
      'corridor': 'uk',
      'pathway': 'student',
      'readinessStage': 'planning',
      'identityLevel': 80,
      'planTier': 'plus',
    };

    test('ops-safe omits name email phone', () {
      final line = CustomerTicketSummary.fromUserMap(
        user,
        canViewPersonalDetails: false,
        uid: 'abc123uid',
      );
      expect(line.contains('Ada'), isFalse);
      expect(line.contains('@'), isFalse);
      expect(line.contains('+44'), isFalse);
      expect(line.contains('M-TEST'), isFalse);
      expect(line.contains('Plus'), isTrue);
      expect(line.contains('UK'), isTrue);
      expect(line.contains('identity 80%'), isTrue);
      expect(line.contains('planning'), isTrue);
    });

    test('privileged includes contact', () {
      final line = CustomerTicketSummary.fromUserMap(
        user,
        canViewPersonalDetails: true,
      );
      expect(line.contains('Ada Lovelace'), isTrue);
      expect(line.contains('ada@gudgide.com'), isTrue);
      expect(line.contains('+447700900123'), isTrue);
    });
  });
}
