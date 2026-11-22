import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/composer_draft_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('save then load restores unfinished composer text', () async {
    const key = 'composer_draft_v1:test';
    await ComposerDraftStore.save(key, 'Halfway through a thought');
    expect(await ComposerDraftStore.load(key), 'Halfway through a thought');
  });

  test('empty save clears the draft so reopen stays blank', () async {
    const key = 'composer_draft_v1:test_clear';
    await ComposerDraftStore.save(key, 'temporary');
    await ComposerDraftStore.save(key, '');
    expect(await ComposerDraftStore.load(key), '');
  });

  test('clear drops a draft after send', () async {
    final key = ComposerDraftStore.keyChatRoom('lounge');
    await ComposerDraftStore.save(key, 'about to send');
    await ComposerDraftStore.clear(key);
    expect(await ComposerDraftStore.load(key), '');
  });

  test('scoped keys keep Journey, chat, and workspace drafts apart', () {
    expect(
      ComposerDraftStore.keyJourneyReply('task-a'),
      isNot(ComposerDraftStore.keyJourneyReply('task-b')),
    );
    expect(
      ComposerDraftStore.keyChatRoom('r1'),
      isNot(ComposerDraftStore.keyAiChat()),
    );
    expect(
      ComposerDraftStore.keyWorkspaceDay('2026-11-22'),
      startsWith('composer_draft_v1:workspace_day:'),
    );
  });
}
