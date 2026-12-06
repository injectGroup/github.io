import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/chat/chat_thread_sheet.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:material_ui/material_ui.dart';

class _FakeChat extends Fake implements CommunityChatService {
  @override
  Stream<List<RoomMessage>> watchThreadReplies(
    String roomId,
    String threadRootId,
  ) =>
      Stream<List<RoomMessage>>.value(const []);
}

void main() {
  testWidgets('ChatThreadSheet shows milestone root and empty replies copy',
      (tester) async {
    final root = RoomMessage(
      id: 'root1',
      authorId: 'u1',
      text: 'Milestone: completed Journey stage 1 — Ready.',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
      messageKind: kMessageKindMilestone,
      contentId: 'stage-1',
      nametag: const AuthorNametag(displayName: 'Ada'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatThreadSheet(
            session: SessionState(),
            chat: _FakeChat(),
            roomId: 'uk_launchpad',
            root: root,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Milestone thread'), findsOneWidget);
    expect(
      find.textContaining('Milestone: completed Journey stage 1'),
      findsOneWidget,
    );
    expect(find.textContaining('No replies yet'), findsOneWidget);
    expect(find.textContaining('Reply in thread'), findsOneWidget);
    expect(find.byTooltip('Attach photo'), findsOneWidget);
  });
}
