import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  test('maskWorkspacePii redacts card and passport-like tokens', () {
    const raw =
        'My card 4111 1111 1111 1111 and passport A12345678 for housing.';
    final masked = maskWorkspacePii(raw);
    expect(masked.contains('4111'), isFalse);
    expect(masked.contains('A12345678'), isFalse);
    expect(masked.contains('[card number removed]'), isTrue);
    expect(masked.contains('[passport number removed]'), isTrue);
    expect(masked.contains('housing'), isTrue);
  });

  test('WorkspaceMonthDoc.monthIdFor formats UTC-style yyyy-MM', () {
    expect(
      WorkspaceMonthDoc.monthIdFor(DateTime(2026, 9, 15)),
      '2026-09',
    );
  });
}
