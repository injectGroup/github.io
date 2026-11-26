import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/ai_resource_steps_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('save then load restores reviewed citation keys after reopen', () async {
    const messageId = 'chat-msg-42';
    await AiResourceStepsStore.save(messageId, {
      'https://www.gov.uk/student-visa',
      'https://www.gov.uk/prove-english-language',
    });

    final restored = await AiResourceStepsStore.load(messageId);
    expect(restored, contains('https://www.gov.uk/student-visa'));
    expect(restored, contains('https://www.gov.uk/prove-english-language'));
    expect(restored.length, 2);
  });

  test('empty save clears checks so uncheck persists', () async {
    const messageId = 'chat-msg-clear';
    await AiResourceStepsStore.save(messageId, {'https://example.com/a'});
    await AiResourceStepsStore.save(messageId, {});
    expect(await AiResourceStepsStore.load(messageId), isEmpty);
  });

  test('different message ids keep checklists apart', () async {
    await AiResourceStepsStore.save('msg-a', {'https://a.example/1'});
    await AiResourceStepsStore.save('msg-b', {'https://b.example/1'});

    expect(await AiResourceStepsStore.load('msg-a'), {'https://a.example/1'});
    expect(await AiResourceStepsStore.load('msg-b'), {'https://b.example/1'});
  });

  test('journeyMessageId is stable for the same task and citation URLs', () {
    const cites = [
      {'title': 'Visa', 'url': 'https://www.gov.uk/student-visa'},
      {'title': 'English', 'url': 'https://www.gov.uk/prove-english-language'},
    ];
    final a = AiResourceStepsStore.journeyMessageId(
      taskId: 'cas-brief',
      citations: cites,
    );
    final b = AiResourceStepsStore.journeyMessageId(
      taskId: 'cas-brief',
      citations: [
        {'title': 'Different title', 'url': 'https://www.gov.uk/student-visa'},
        {'title': 'Other', 'url': 'https://www.gov.uk/prove-english-language'},
      ],
    );
    final otherTask = AiResourceStepsStore.journeyMessageId(
      taskId: 'other-task',
      citations: cites,
    );

    expect(a, b);
    expect(a, isNot(otherTask));
    expect(a, startsWith('journey:cas-brief:'));
  });

  test('long journey message ids still round-trip through prefs', () async {
    final longUrl = 'https://www.gov.uk/${'path/' * 40}doc';
    final messageId = AiResourceStepsStore.journeyMessageId(
      taskId: 'task-long',
      citations: [
        {'title': 'A', 'url': longUrl},
        {'title': 'B', 'url': '$longUrl-b'},
      ],
    );
    expect(AiResourceStepsStore.prefsKey(messageId).length, lessThan(220));

    await AiResourceStepsStore.save(messageId, {longUrl});
    expect(await AiResourceStepsStore.load(messageId), {longUrl});
  });
}
