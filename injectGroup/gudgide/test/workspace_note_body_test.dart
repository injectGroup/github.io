import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_note_body.dart';

void main() {
  test('parses checkbox lines into a checklist group', () {
    const body = '''
Pack for London
- [ ] Buy SIM
- [x] Confirm CAS
- [ ] Book TB test
''';
    final blocks = parseWorkspaceNoteBody(body);
    expect(blocks.length, 2);
    expect(blocks[0], isA<WorkspaceNoteParagraph>());
    final group = blocks[1] as WorkspaceNoteChecklistGroup;
    expect(group.items.length, 3);
    expect(group.items[0].checked, isFalse);
    expect(group.items[1].checked, isTrue);
    expect(group.items[1].label, 'Confirm CAS');
  });

  test('promotes plain bullet runs into checklists', () {
    const body = '''
Steps
- Open student account
- Transfer funds
- Set up rent
''';
    final blocks = parseWorkspaceNoteBody(body);
    final group = blocks.whereType<WorkspaceNoteChecklistGroup>().single;
    expect(group.items.length, 3);
    expect(group.items.every((e) => !e.checked), isTrue);
  });

  test('strips markdown headings and rewrites toggles', () {
    const body = '''
## Relocation
- [ ] Visa biometrics
- [ ] Housing deposit
''';
    final blocks = parseWorkspaceNoteBody(body);
    expect(blocks.first, isA<WorkspaceNoteHeading>());
    expect((blocks.first as WorkspaceNoteHeading).text, 'Relocation');

    final next = rewriteNoteBodyWithChecklist(
      originalBody: body,
      groupIndex: 0,
      itemIndex: 0,
      checked: true,
    );
    expect(next, contains('- [x] Visa biometrics'));
    expect(next, contains('- [ ] Housing deposit'));
    expect(next, isNot(contains('##')));
  });

  test('preview and progress helpers', () {
    const body = '- [x] One\n- [ ] Two\n- [ ] Three';
    expect(noteChecklistProgress(body), 33);
    expect(notePreviewPlain(body), contains('1 of 3 done'));
  });

  test('plain display strips markdown markers', () {
    expect(notePlainDisplayText('**Bold** tip'), 'Bold tip');
    expect(notePlainDisplayText('## Heading'), 'Heading');
  });

  test('NoteDraft round-trips without exposing markdown to members', () {
    final draft = NoteDraft.fromNote(
      topic: 'Relocation',
      body: '## Pack\n- [x] SIM\n- [ ] Bank\nKeep **receipts**.',
    );
    expect(draft.title, 'Relocation');
    expect(draft.blocks.whereType<NoteDraftChecklistBlock>().single.items.length, 2);
    final textBlocks = draft.blocks.whereType<NoteDraftTextBlock>().toList();
    expect(textBlocks.any((b) => b.text.contains('##')), isFalse);
    expect(textBlocks.any((b) => b.text.contains('**')), isFalse);
    expect(textBlocks.any((b) => b.text.contains('receipts')), isTrue);

    final stored = draft.toStorageBody();
    expect(stored, contains('- [x] SIM'));
    expect(stored, contains('- [ ] Bank'));
    expect(stored, isNot(contains('##')));
  });
}
