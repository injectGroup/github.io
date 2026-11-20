import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/chat/chat_scroll_anchor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('anchor round-trips per room and clears at the bottom', () async {
    expect(await ChatScrollAnchor.load('room-a'), isNull);

    await ChatScrollAnchor.save('room-a', 'm42');
    await ChatScrollAnchor.save('room-b', 'm7');
    expect(await ChatScrollAnchor.load('room-a'), 'm42');
    expect(await ChatScrollAnchor.load('room-b'), 'm7');

    await ChatScrollAnchor.save('room-a', null);
    expect(await ChatScrollAnchor.load('room-a'), isNull);
    expect(await ChatScrollAnchor.load('room-b'), 'm7');
  });

  test('restorableAnchor falls back to newest when the message is gone', () {
    expect(restorableAnchor('m2', ['m1', 'm2', 'm3']), 'm2');
    expect(restorableAnchor('old', ['m1', 'm2']), isNull);
    expect(restorableAnchor(null, ['m1']), isNull);
  });
}
