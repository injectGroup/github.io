import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/org_departments.dart';

void main() {
  test('seeds seven departments with teams', () {
    expect(GudGideOrg.departments, hasLength(7));
    for (final d in GudGideOrg.departments) {
      expect(d.id, isNotEmpty);
      expect(d.label, isNotEmpty);
      expect(d.teams, isNotEmpty);
      expect(GudGideOrg.departmentById(d.id), same(d));
      for (final t in d.teams) {
        expect(GudGideOrg.teamById(d.id, t.id), same(t));
      }
    }
  });

  test('resolves labels from ids', () {
    expect(
      GudGideOrg.departmentLabel('trust_safety'),
      GudGideOrg.trustSafety.label,
    );
    expect(
      GudGideOrg.teamLabel('trust_safety', 'ts_hitl'),
      'HITL escalations',
    );
  });
}
