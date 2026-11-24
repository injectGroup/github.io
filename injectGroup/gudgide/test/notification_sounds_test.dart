import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/notification_sounds.dart';

void main() {
  group('GudgideNotificationSound', () {
    test('message and system defaults differ', () {
      expect(
        GudgideNotificationSound.messageDefault,
        GudgideNotificationSound.tide,
      );
      expect(
        GudgideNotificationSound.systemDefault,
        GudgideNotificationSound.haze,
      );
      expect(
        GudgideNotificationSound.messageDefault,
        isNot(GudgideNotificationSound.systemDefault),
      );
    });

    test('fromId falls back when unknown', () {
      expect(
        GudgideNotificationSound.fromId(
          'nope',
          fallback: GudgideNotificationSound.ember,
        ),
        GudgideNotificationSound.ember,
      );
      expect(
        GudgideNotificationSound.fromId(
          'TIDE',
          fallback: GudgideNotificationSound.haze,
        ),
        GudgideNotificationSound.tide,
      );
    });

    test('asset and platform names stay in sync', () {
      for (final tone in GudgideNotificationSound.values) {
        expect(tone.assetPath, 'assets/sounds/gg_${tone.id}.wav');
        expect(tone.platformFileName, 'gg_${tone.id}');
      }
    });
  });
}
