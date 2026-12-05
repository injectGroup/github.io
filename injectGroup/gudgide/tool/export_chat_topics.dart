import 'dart:convert';
import 'dart:io';

import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';

/// Writes Functions `chatTopics.json` from canonical Dart taxonomy.
void main() {
  // Why: always emit taskIds (including []) so chat_topic_taxonomy_test
  // can compare row['taskIds'] == topic.taskIds without null drift.
  final rows = <Map<String, Object?>>[
    for (final t in kChatTopicTaxonomy)
      {
        'bucket': t.bucket,
        'tag': t.tag,
        'stages': t.stages,
        'taskIds': t.taskIds,
        if (t.corridor != null) 'corridor': t.corridor,
      },
  ];
  final out = File('functions/lib/data/chatTopics.json');
  // Compact one-object-per-line matches the hand-maintained Functions style.
  final buf = StringBuffer('[\n');
  for (var i = 0; i < rows.length; i++) {
    buf.write('  ${jsonEncode(rows[i])}');
    if (i < rows.length - 1) buf.write(',');
    buf.write('\n');
  }
  buf.write(']\n');
  out.writeAsStringSync(buf.toString());
  stdout.writeln('Wrote ${rows.length} topics → ${out.path}');
}
