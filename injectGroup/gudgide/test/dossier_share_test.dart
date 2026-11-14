import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/journey_service.dart';

void main() {
  test('normalizeInviteEmail lowercases and trims', () {
    expect(
      JourneyService.normalizeInviteEmail('  Ada@Example.COM '),
      'ada@example.com',
    );
  });

  test('dossierShareLink uses gudgide hosting query param', () {
    expect(
      JourneyService.dossierShareLink('share-123'),
      'https://gudgide.web.app/?dossier=share-123',
    );
  });

  test('DossierShare round-trips Firestore map', () {
    final share = DossierShare(
      id: 'abc',
      ownerUid: 'uid1',
      inviteeEmail: 'advisor@example.com',
      role: DossierShareRole.family,
      token: 'tok',
      status: 'pending',
      ownerLabel: 'Ada',
    );
    final again = DossierShare.fromFirestore('abc', share.toFirestore());
    expect(again.inviteeEmail, 'advisor@example.com');
    expect(again.role, DossierShareRole.family);
    expect(again.ownerLabel, 'Ada');
    expect(again.role.label, 'Family');
  });
}
