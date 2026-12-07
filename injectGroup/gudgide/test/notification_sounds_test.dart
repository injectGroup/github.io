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

    test('alarm default is Beacon and not a soft tone', () {
      expect(
        GudgideNotificationSound.alarmDefault,
        GudgideNotificationSound.beacon,
      );
      expect(GudgideNotificationSound.beacon.isSoftTone, isFalse);
      expect(
        GudgideNotificationSound.softSelectable,
        isNot(contains(GudgideNotificationSound.beacon)),
      );
      expect(
        GudgideNotificationSound.softSelectable.toSet(),
        {
          GudgideNotificationSound.tide,
          GudgideNotificationSound.haze,
          GudgideNotificationSound.ember,
        },
      );
      expect(
        GudgideNotificationSound.alarmSelectable,
        contains(GudgideNotificationSound.beacon),
      );
      expect(
        GudgideNotificationSound.alarmSelectable.length,
        GudgideNotificationSound.values.length,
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
      expect(
        GudgideNotificationSound.fromId(
          'beacon',
          fallback: GudgideNotificationSound.haze,
        ),
        GudgideNotificationSound.beacon,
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
