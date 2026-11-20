import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';

void main() {
  test('tags are unique, lowercase and safe next to the contact filter', () {
    final tags = kChatTopicTaxonomy.map((t) => t.tag).toList();
    expect(tags.toSet().length, tags.length);
    for (final tag in tags) {
      expect(tag, matches(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$')));
    }
  });

  test('every mapped task id exists in the catalogue', () {
    final ids = JourneyCatalog.allTasks.map((t) => t.id).toSet();
    for (final topic in kChatTopicTaxonomy) {
      for (final id in topic.taskIds) {
        expect(ids, contains(id), reason: '#${topic.tag} -> $id');
      }
    }
  });

  test('stage numbers are 1 to 7 and every stage has topics', () {
    for (final topic in kChatTopicTaxonomy) {
      expect(topic.stages, isNotEmpty, reason: topic.tag);
      expect(
        topic.stages.every((s) => s >= 1 && s <= 7),
        isTrue,
        reason: topic.tag,
      );
    }
    for (var stage = 1; stage <= 7; stage++) {
      expect(
        kChatTopicTaxonomy.any((t) => t.stages.contains(stage)),
        isTrue,
        reason: 'stage $stage',
      );
    }
  });

  test('corridor-only topics map to tasks of the same corridor', () {
    final byId = {for (final t in JourneyCatalog.allTasks) t.id: t};
    for (final topic in kChatTopicTaxonomy.where((t) => t.corridor != null)) {
      for (final id in topic.taskIds) {
        expect(byId[id]!.corridorScope, topic.corridor, reason: topic.tag);
      }
    }
  });

  test('rankedTopicTags puts the stage topics first', () {
    final tags = rankedTopicTags(4);
    final stageTags = {
      for (final t in kChatTopicTaxonomy)
        if (t.stages.contains(4)) t.tag,
    };
    expect(tags.take(stageTags.length).toSet(), stageTags);
    expect(tags, contains('visa')); // long tail stays reachable
    expect(tags.indexOf('council-tax'), lessThan(tags.indexOf('visa')));
  });

  test('rankedTopicTags hides Nigeria-only topics for the UK corridor', () {
    expect(
      rankedTopicTags(1, corridor: Corridor.nigeria),
      contains('nin-passport'),
    );
    expect(
      rankedTopicTags(1, corridor: Corridor.uk),
      isNot(contains('nin-passport')),
    );
  });

  test('Functions topic list matches the Dart taxonomy', () {
    // Why: the research job reads functions/lib/data/chatTopics.json while the
    // app reads kChatTopicTaxonomy; drift would research the wrong topics.
    final json = jsonDecode(
      File('functions/lib/data/chatTopics.json').readAsStringSync(),
    ) as List<dynamic>;
    expect(json.length, kChatTopicTaxonomy.length);
    for (var i = 0; i < json.length; i++) {
      final row = json[i] as Map<String, dynamic>;
      final topic = kChatTopicTaxonomy[i];
      expect(row['tag'], topic.tag);
      expect(row['bucket'], topic.bucket, reason: topic.tag);
      expect(row['stages'], topic.stages, reason: topic.tag);
      expect(row['taskIds'], topic.taskIds, reason: topic.tag);
      expect(row['corridor'], topic.corridor, reason: topic.tag);
    }
    expect(researchTopics.length, 63);
  });
}
