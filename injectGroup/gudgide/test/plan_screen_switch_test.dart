import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source contract: Plus members must still see Free with a Switch to Free path.
void main() {
  test('Plan keeps Free available after Plus with Switch to Free', () {
    final source = File('lib/features/plan/plan_screen.dart').readAsStringSync();
    expect(source.contains('free-hidden'), isFalse);
    expect(source.contains('Switch to Free'), isTrue);
    expect(source.contains('_openSwitchToFree'), isTrue);
    expect(source.contains('_SwitchToFreeConfirmSheet'), isTrue);
    expect(source.contains('_refreshAppleEntitlement'), isTrue);
    expect(source.contains('billingPlus'), isTrue);
  });

  test('AppSheetHeader uses solid scheme chrome not liquid glass', () {
    final source = File('lib/widgets/app_sheet_header.dart').readAsStringSync();
    expect(source.contains('LiquidGlassMaterial'), isFalse);
    expect(source.contains('surfaceContainerHighest'), isTrue);
    expect(source.contains('IconButton.styleFrom'), isTrue);
  });
}
