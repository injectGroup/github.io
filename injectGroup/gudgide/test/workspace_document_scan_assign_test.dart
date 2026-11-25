import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';

void main() {
  group('autoAssignScanToTargets', () {
    test('fills consecutive slots from the opened index', () {
      final map = autoAssignScanToTargets(
        scanCount: 2,
        targetCount: 2,
        startIndex: 0,
      );
      expect(map, [0, 1]);
    });

    test('starts mid-book for passport-style fill-forward', () {
      final map = autoAssignScanToTargets(
        scanCount: 3,
        targetCount: 5,
        startIndex: 2,
      );
      expect(map, [2, 3, 4]);
    });

    test('nulls extras past the end of the book', () {
      final map = autoAssignScanToTargets(
        scanCount: 3,
        targetCount: 2,
        startIndex: 1,
      );
      expect(map, [1, null, null]);
    });
  });
}
