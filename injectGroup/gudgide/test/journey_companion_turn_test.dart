import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_models.dart';

void main() {
  test('JourneyCompanionTurn round-trips citations via history map + Firestore', () {
    const turn = JourneyCompanionTurn(
      role: 'model',
      text: 'Here is the Student visa page.',
      citations: [
        {
          'title': 'Student visa',
          'url': 'https://www.gov.uk/student-visa',
        },
      ],
    );

    final history = turn.toHistoryMap();
    expect(history['role'], 'model');
    expect(history['citations'], contains('https://www.gov.uk/student-visa'));

    final restored = JourneyCompanionTurn.fromHistoryMap(history);
    expect(restored.citations, hasLength(1));
    expect(restored.citations.single['url'], 'https://www.gov.uk/student-visa');
    expect(restored.citations.single['title'], 'Student visa');

    final firestore = turn.toFirestore();
    final parsed = JourneyCompanionTurn.tryParse(firestore);
    expect(parsed, isNotNull);
    expect(parsed!.citations.single['url'], 'https://www.gov.uk/student-visa');
  });

  test('JourneyCompanionTurn drops citation rows without a url', () {
    final parsed = JourneyCompanionTurn.tryParse({
      'role': 'model',
      'text': 'Hello',
      'citations': [
        {'title': 'Broken', 'url': ''},
        {'title': 'OK', 'url': 'https://www.gov.uk/'},
      ],
    });
    expect(parsed, isNotNull);
    expect(parsed!.citations, hasLength(1));
    expect(parsed.citations.single['url'], 'https://www.gov.uk/');
  });
}
