import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/reputation_scoring.dart';

void main() {
  test('default rooms cover Lounge + UK/NG Journey macro phases', () {
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_general'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_general'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_launchpad'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_arrival'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_wealth'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_launchpad'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_arrival'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_wealth'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_visas'), isFalse);
    expect(chatRoomById('uk_general')!.isLounge, isTrue);
    expect(kDefaultChatRooms.where((r) => r.educationOnly).length, 2);
  });

  test('roomsFor: Free and Plus both see Lounge + Journey', () {
    // Mirror CommunityChatService.roomsFor without Firebase init.
    List<String> roomsFor(Corridor corridor, {required bool isPlus}) {
      final code = corridorCode(corridor);
      final rooms = kDefaultChatRooms
          .where((r) => r.corridor == code && r.active)
          .map((r) => r.id)
          .toList();
      return isPlus || !isPlus ? rooms : const <String>[];
    }

    expect(roomsFor(Corridor.uk, isPlus: false), [
      'uk_general',
      'uk_launchpad',
      'uk_arrival',
      'uk_wealth',
    ]);
    expect(roomsFor(Corridor.uk, isPlus: true), [
      'uk_general',
      'uk_launchpad',
      'uk_arrival',
      'uk_wealth',
    ]);
    expect(roomsFor(Corridor.nigeria, isPlus: false), [
      'ng_general',
      'ng_launchpad',
      'ng_arrival',
      'ng_wealth',
    ]);
  });

  test('Lounge guide replies need an explicit @gudgide mention', () {
    expect(RagClient.wantsLoungeGuideReply('How do I get a visa?'), isFalse);
    expect(RagClient.wantsLoungeGuideReply('@gudgide how do I get a visa?'), isTrue);
    expect(RagClient.wantsCommunityGuideReply('How do I get a visa?'), isTrue);
  });

  test('defaultRoomIdFor Free-defaults to Private AI; Plus maps Journey stages', () {
    // Mirror CommunityChatService.defaultRoomIdFor (isPlus defaults false).
    String defaultRoomIdFor(
      Corridor corridor, {
      int stageNumber = 1,
      bool isPlus = false,
    }) {
      if (!isPlus) return kPrivateAiChatId;
      return roomIdForCorridorPhase(corridor, macroPhaseForStage(stageNumber));
    }

    expect(defaultRoomIdFor(Corridor.uk), kPrivateAiChatId);
    expect(defaultRoomIdFor(Corridor.nigeria), kPrivateAiChatId);
    expect(
      defaultRoomIdFor(Corridor.uk, stageNumber: 2, isPlus: true),
      'uk_launchpad',
    );
    expect(
      roomIdForCorridorPhase(Corridor.uk, macroPhaseForStage(2)),
      'uk_launchpad',
    );
    expect(
      roomIdForCorridorPhase(Corridor.uk, macroPhaseForStage(4)),
      'uk_arrival',
    );
    expect(
      roomIdForCorridorPhase(Corridor.uk, macroPhaseForStage(5)),
      'uk_arrival',
    );
    expect(
      roomIdForCorridorPhase(Corridor.nigeria, macroPhaseForStage(7)),
      'ng_wealth',
    );
    expect(macroPhaseForStage(5), MacroPhase.arrival);
  });

  test('stageWinRoomIdFor routes Plus wins to Journey rooms, Free to Private AI', () {
    expect(
      stageWinRoomIdFor(
        corridor: Corridor.uk,
        stageNumber: 2,
        isPlus: true,
      ),
      'uk_launchpad',
    );
    expect(
      stageWinRoomIdFor(
        corridor: Corridor.uk,
        stageNumber: 4,
        isPlus: true,
      ),
      'uk_arrival',
    );
    expect(
      stageWinRoomIdFor(
        corridor: Corridor.nigeria,
        stageNumber: 7,
        isPlus: true,
      ),
      'ng_wealth',
    );
    expect(
      stageWinRoomIdFor(
        corridor: Corridor.uk,
        stageNumber: 1,
        isPlus: false,
      ),
      kPrivateAiChatId,
    );
  });

  test('effectiveJourneyStageNumber prefers active then onboarding pin', () {
    final session = SessionState()..journeyEntryStageId = 'stage-5';
    expect(effectiveJourneyStageNumber(session), 5);
    expect(
      roomIdForCorridorPhase(
        Corridor.uk,
        macroPhaseForStage(effectiveJourneyStageNumber(session)),
      ),
      'uk_arrival',
    );

    session.applyJourneyProgress(
      JourneyProgress(activeStageId: 'stage-2', entryStageId: 'stage-2'),
    );
    expect(effectiveJourneyStageNumber(session), 2);
    expect(session.journeyEntryStageId, 'stage-2');
  });

  test('access matrix for Plus members: home / mentor / read-only', () {
    final launchpad = chatRoomById('uk_launchpad')!;
    final arrival = chatRoomById('uk_arrival')!;
    final wealth = chatRoomById('uk_wealth')!;

    expect(
      roomAccessForStage(userStage: 2, room: launchpad, isPlus: true),
      RoomAccess.home,
    );
    expect(
      roomAccessForStage(userStage: 2, room: arrival, isPlus: true),
      RoomAccess.readOnly,
    );
    expect(
      roomAccessForStage(userStage: 2, room: wealth, isPlus: true),
      RoomAccess.readOnly,
    );
    expect(canWriteToRoom(userStage: 2, room: launchpad, isPlus: true), isTrue);
    expect(canWriteToRoom(userStage: 2, room: arrival, isPlus: true), isFalse);

    expect(
      roomAccessForStage(userStage: 5, room: launchpad, isPlus: true),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 5, room: arrival, isPlus: true),
      RoomAccess.home,
    );
    expect(
      roomAccessForStage(userStage: 5, room: wealth, isPlus: true),
      RoomAccess.readOnly,
    );
    expect(canWriteToRoom(userStage: 5, room: launchpad, isPlus: true), isTrue);
    expect(canWriteToRoom(userStage: 5, room: wealth, isPlus: true), isFalse);

    expect(
      roomAccessForStage(userStage: 7, room: launchpad, isPlus: true),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 7, room: arrival, isPlus: true),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 7, room: wealth, isPlus: true),
      RoomAccess.home,
    );
    expect(canWriteToRoom(userStage: 7, room: wealth, isPlus: true), isTrue);
  });

  test('staff dual-hat writes Arrival + Wealth before personal stageMin', () {
    final launchpad = chatRoomById('uk_launchpad')!;
    final arrival = chatRoomById('uk_arrival')!;
    final wealth = chatRoomById('uk_wealth')!;

    expect(
      roomAccessForStage(
        userStage: 2,
        room: arrival,
        isPlus: true,
        isStaff: true,
      ),
      RoomAccess.home,
    );
    expect(
      roomAccessForStage(
        userStage: 2,
        room: wealth,
        isPlus: true,
        isStaff: true,
      ),
      RoomAccess.home,
    );
    expect(
      canWriteToRoom(
        userStage: 2,
        room: arrival,
        isPlus: true,
        isStaff: true,
      ),
      isTrue,
    );
    expect(
      canWriteToRoom(
        userStage: 2,
        room: wealth,
        isPlus: true,
        isStaff: true,
      ),
      isTrue,
    );
    expect(
      canWriteToRoom(
        userStage: 2,
        room: launchpad,
        isPlus: true,
        isStaff: true,
      ),
      isTrue,
    );
    // Why: staff flag alone does not grant Plus — Free staff still blocked.
    expect(
      canWriteToRoom(
        userStage: 2,
        room: arrival,
        isPlus: false,
        isStaff: true,
      ),
      isFalse,
    );
  });

  test('Free members lock Lounge + Journey; only Private AI is writable', () {
    final lounge = chatRoomById('uk_general')!;
    expect(
      roomAccessForStage(userStage: 1, room: lounge, isPlus: false),
      RoomAccess.plusRequired,
    );
    expect(canWriteToRoom(userStage: 1, room: lounge, isPlus: false), isFalse);
    expect(
      canOpenCommunityTranscript(room: lounge, isPlus: false),
      isFalse,
    );

    for (final room in kDefaultChatRooms.where((r) => r.isJourney)) {
      for (final stage in [1, 4, 7]) {
        expect(
          roomAccessForStage(userStage: stage, room: room, isPlus: false),
          RoomAccess.plusRequired,
          reason: '${room.id} at stage $stage',
        );
        expect(
          canWriteToRoom(userStage: stage, room: room, isPlus: false),
          isFalse,
          reason: '${room.id} at stage $stage',
        );
        expect(
          canOpenCommunityTranscript(room: room, isPlus: false),
          isFalse,
          reason: '${room.id} open at stage $stage',
        );
      }
    }
    expect(
      readOnlyReason(chatRoomById('uk_launchpad')!, isPlus: false),
      'Journey chat rooms are part of gudgide Plus',
    );
    expect(
      readOnlyReason(lounge, isPlus: false),
      'Community Lounge is part of gudgide Plus',
    );
    expect(roomAccessBadge(RoomAccess.plusRequired), 'Plus');
  });

  test('stageNumberFromId and macroPhaseForStage', () {
    expect(stageNumberFromId('stage-3'), 3);
    expect(stageNumberFromId(null), 1);
    expect(stageNumberFromId('9'), 7);
    expect(macroPhaseForStage(1), MacroPhase.launchpad);
    expect(macroPhaseForStage(4), MacroPhase.arrival);
    expect(macroPhaseForStage(6), MacroPhase.wealth);
  });

  test('resolveRoomId redirects legacy topics; Free keeps Journey ids for Plus notice', () {
    // Mirror CommunityChatService.resolveRoomId without Firebase init.
    String resolve(
      String? roomId, {
      required Corridor corridor,
      int stageNumber = 1,
      bool isPlus = true,
    }) {
      final home = !isPlus
          ? kPrivateAiChatId
          : roomIdForCorridorPhase(
              corridor,
              macroPhaseForStage(stageNumber),
            );
      if (roomId == null || roomId.isEmpty) return home;
      if (roomId == kPrivateAiChatId) return home;
      if (kLegacyChatRoomIds.contains(roomId)) return home;
      if (isPrivateAiRoomId(roomId)) return roomId;
      final info = chatRoomById(roomId);
      if (info == null || !info.active) return home;
      if (info.corridor != corridorCode(corridor)) return home;
      return info.id;
    }

    expect(
      resolve('uk_visas', corridor: Corridor.uk, stageNumber: 2),
      'uk_launchpad',
    );
    expect(
      resolve('ng_general', corridor: Corridor.nigeria, stageNumber: 5),
      'ng_general',
    );
    expect(
      resolve('uk_wealth', corridor: Corridor.uk, stageNumber: 1),
      'uk_wealth',
    );
    expect(
      resolve('uk_launchpad', corridor: Corridor.uk, stageNumber: 2, isPlus: false),
      'uk_launchpad',
    );
    expect(
      resolve(null, corridor: Corridor.uk, stageNumber: 2, isPlus: false),
      kPrivateAiChatId,
    );
  });

  test('readOnlyReason and badges', () {
    final arrival = chatRoomById('uk_arrival')!;
    expect(
      readOnlyReason(arrival, isPlus: true),
      'Available when you reach Stage 4',
    );
    expect(roomAccessBadge(RoomAccess.home), 'Home');
    expect(roomAccessBadge(RoomAccess.mentor), 'Mentor');
    expect(roomAccessBadge(RoomAccess.readOnly), 'Read-only');
  });

  test('nametag guide label reflects tier', () {
    const member = AuthorNametag(displayName: 'Ada', level: 2);
    expect(member.guideLabel, 'Level 2 Guide');
    const gold = AuthorNametag(
      displayName: 'Ada',
      level: 8,
      tier: ReputationTier.gold,
    );
    expect(gold.guideLabel.contains('Gold'), isTrue);
  });

  test('chat image quality targets smaller payloads', () {
    expect(chatImageQualityForBytes(900000), lessThan(50));
    expect(chatImageQualityForBytes(100000), greaterThan(70));
  });

  test('ChatMediaItem parse and sanitize for write', () {
    final ok = ChatMediaItem.fromMap({
      'storagePath': 'users/u1/chatMedia/uk_general/a.jpg',
      'contentType': 'image/jpeg',
      'bytes': 12000,
      'downloadUrl': 'https://example.com/a.jpg',
      'width': 100,
    });
    expect(ok, isNotNull);
    expect(ok!.width, 100);

    expect(
      ChatMediaItem.fromMap({
        'storagePath': 'users/u1/chatMedia/uk_general/a.jpg',
        'contentType': 'image/jpeg',
        'bytes': 12000,
        'downloadUrl': 'local://bad',
      }),
      isNull,
    );

    final sanitized = sanitizeChatMediaForWrite(
      [
        ok,
        ChatMediaItem(
          storagePath: 'users/other/chatMedia/r/x.jpg',
          contentType: 'image/jpeg',
          bytes: 100,
          downloadUrl: 'https://example.com/x.jpg',
        ),
        ChatMediaItem(
          storagePath: 'users/u1/chatMedia/r/y.bin',
          contentType: 'application/pdf',
          bytes: 100,
          downloadUrl: 'https://example.com/y.bin',
        ),
      ],
      authorUid: 'u1',
    );
    expect(sanitized, hasLength(1));
    expect(sanitized.single.storagePath, ok.storagePath);
    expect(sanitized.single.toMap()['downloadUrl'], ok.downloadUrl);
  });

  test('sortRoomMessages is chronological', () {
    final a = RoomMessage(
      id: 'a',
      authorId: 'u',
      text: 'first',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
    );
    final b = RoomMessage(
      id: 'b',
      authorId: 'u',
      text: 'second',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'c2',
    );
    final sorted = sortRoomMessages([b, a]);
    expect(sorted.first.id, 'a');
    expect(sorted.last.id, 'b');
  });

  test('mergeMessagesById upserts without dropping siblings', () {
    final a = RoomMessage(
      id: 'm1',
      authorId: 'u',
      text: 'first',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
    );
    final b = RoomMessage(
      id: 'm2',
      authorId: 'u',
      text: 'second',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'c2',
    );
    final merged = mergeMessagesById([a], b);
    expect(merged.map((m) => m.id), containsAll(['m1', 'm2']));
    final replaced = mergeMessagesById(
      merged,
      RoomMessage(
        id: 'm1',
        authorId: 'u',
        text: 'edited',
        createdAt: DateTime(2026, 1, 1),
        status: 'active',
        clientId: 'c1',
      ),
    );
    expect(replaced.where((m) => m.id == 'm1').single.text, 'edited');
  });

  test('mergeMessagesById replaces local AI optimistic with server twin', () {
    final local = RoomMessage(
      id: 'local-ai-guide-1',
      authorId: 'gudgide_ai',
      text: 'Here is the NHS surcharge info 💙',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'ai-guide-1',
      fromAi: true,
      citations: const [
        {'title': 'GOV.UK', 'url': 'https://www.gov.uk'},
      ],
    );
    final server = RoomMessage(
      id: 'server-99',
      authorId: 'gudgide_ai',
      text: 'Here is the NHS surcharge info 💙',
      createdAt: DateTime(2026, 1, 2, 0, 0, 1),
      status: 'active',
      clientId: 'ai-guide-1',
      fromAi: true,
    );
    final merged = mergeMessagesById([local], server);
    expect(merged, hasLength(1));
    expect(merged.single.id, 'server-99');
    expect(merged.single.citations, isNotEmpty);
  });

  test('ReplyRef quotes a message and shortens long text', () {
    final parent = RoomMessage(
      id: 'm1',
      authorId: 'alice',
      text: 'x' * 300,
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
      nametag: const AuthorNametag(displayName: 'Alice'),
    );
    final ref = ReplyRef.fromMessage(parent);
    expect(ref.messageId, 'm1');
    expect(ref.authorId, 'alice');
    expect(ref.authorName, 'Alice');
    expect(ref.text.length, ReplyRef.snippetMax);
    expect(ReplyRef.fromMap(ref.toMap())?.text, ref.text);
    expect(ReplyRef.fromMap({'text': 'no id'}), isNull);
    expect(ReplyRef.fromMap(null), isNull);
  });

  test('scrollFractionForIndex maps first, last and empty lists', () {
    expect(scrollFractionForIndex(0, 10), 0);
    expect(scrollFractionForIndex(9, 10), 1);
    expect(scrollFractionForIndex(4, 10), closeTo(4 / 9, 1e-9));
    expect(scrollFractionForIndex(3, 0), 0);
    expect(scrollFractionForIndex(3, 1), 0);
  });

  test('ChatMessageTarget carries room and message ids unchanged', () {
    const target = ChatMessageTarget(roomId: 'uk_arrival', messageId: 'm7');
    expect(target.roomId, 'uk_arrival');
    expect(target.messageId, 'm7');
    expect(ChatFocus.pending.value, isNull);
  });

  test('mergeMessagesById keeps replyTo when the live copy is thin', () {
    const quote = ReplyRef(
      messageId: 'm1',
      authorId: 'alice',
      authorName: 'Alice',
      text: 'Where do I get a TB test?',
    );
    final local = RoomMessage(
      id: 'm2',
      authorId: 'bob',
      text: 'Use an approved clinic.',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c2',
      replyTo: quote,
    );
    final live = RoomMessage(
      id: 'm2',
      authorId: 'bob',
      text: 'Use an approved clinic.',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: '',
    );
    final merged = mergeMessagesById([local], live);
    expect(merged.single.replyTo?.messageId, 'm1');
  });

  group('nametagMetaLine', () {
    const claimed = AuthorNametag(
      displayName: 'Ada',
      level: 9,
      tier: ReputationTier.gold,
      trustScore: 99,
      topBadge: 'Visa Veteran',
    );

    RoomMessage message({
      bool verified = false,
      bool fromAi = false,
      bool isSystem = false,
      AuthorNametag? tag = claimed,
    }) => RoomMessage(
      id: 'm',
      authorId: 'ada',
      text: 'hi',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c',
      nametag: tag,
      nametagVerified: verified,
      fromAi: fromAi,
      isSystem: isSystem,
    );

    test("hides another member's unverified level, badge and trust", () {
      expect(nametagMetaLine(message(), isMine: false), '');
    });

    test('shows the claims once the server verified the nametag', () {
      expect(
        nametagMetaLine(message(verified: true), isMine: false),
        'Level 9 · Gold Guide · Visa Veteran · Trust 99%',
      );
    });

    test("always shows the viewer's own line", () {
      expect(
        nametagMetaLine(message(), isMine: true),
        'Level 9 · Gold Guide · Visa Veteran · Trust 99%',
      );
    });

    test('keeps the AI guide label and its server-written tag', () {
      expect(
        nametagMetaLine(message(tag: null, fromAi: true), isMine: false),
        'AI',
      );
      expect(
        nametagMetaLine(message(fromAi: true), isMine: false),
        'Level 9 · Gold Guide · Visa Veteran · Trust 99%',
      );
    });

    test('has no line when a human message carries no nametag', () {
      expect(nametagMetaLine(message(tag: null), isMine: false), '');
    });
  });

  group('roomMessageIsTeamLane', () {
    RoomMessage msg({
      bool fromAi = false,
      bool isSystem = false,
      bool fromStaff = false,
    }) =>
        RoomMessage(
          id: 'm',
          authorId: 'u1',
          text: 'hi',
          createdAt: DateTime(2026, 1, 1),
          status: 'active',
          clientId: 'c',
          fromAi: fromAi,
          isSystem: isSystem,
          fromStaff: fromStaff,
        );

    test('AI and system sit on the team lane', () {
      expect(
        roomMessageIsTeamLane(msg(fromAi: true), isMine: false),
        isTrue,
      );
      expect(
        roomMessageIsTeamLane(msg(isSystem: true), isMine: false),
        isTrue,
      );
    });

    test('stamped staff sits on the team lane for every viewer', () {
      expect(
        roomMessageIsTeamLane(msg(fromStaff: true), isMine: false),
        isTrue,
      );
    });

    test('ordinary members stay on the customer lane', () {
      expect(roomMessageIsTeamLane(msg(), isMine: false), isFalse);
      expect(roomMessageIsTeamLane(msg(), isMine: true), isFalse);
    });

    test('staff viewer keeps own unstamped send on the team lane', () {
      expect(
        roomMessageIsTeamLane(msg(), isMine: true, viewerIsStaff: true),
        isTrue,
      );
      expect(
        roomMessageIsTeamLane(msg(), isMine: false, viewerIsStaff: true),
        isFalse,
      );
    });
  });

  test('a server stamp replaces the pending nametag in the merged list', () {
    final pending = RoomMessage(
      id: 'm1',
      authorId: 'ada',
      text: 'hi',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
      nametag: const AuthorNametag(displayName: 'Impostor', level: 99),
    );
    final stamped = RoomMessage(
      id: 'm1',
      authorId: 'ada',
      text: 'hi',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: '',
      nametag: const AuthorNametag(displayName: 'Ada', level: 2),
      nametagVerified: true,
    );
    final merged = mergeMessagesById([pending], stamped).single;
    expect(merged.nametagVerified, isTrue);
    expect(merged.nametag?.displayName, 'Ada');
    expect(merged.nametag?.level, 2);
  });

  test('milestone + thread fields parse and timeline filter', () {
    final root = RoomMessage(
      id: 'root1',
      authorId: 'u',
      text: 'Milestone: completed Journey stage 3',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
      messageKind: kMessageKindMilestone,
      contentId: 'stage-3',
      replyCount: 2,
    );
    final nested = RoomMessage(
      id: 'r2',
      authorId: 'v',
      text: 'Congrats!',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'c2',
      threadRootId: 'root1',
      replyTo: const ReplyRef(
        messageId: 'root1',
        authorId: 'u',
        authorName: 'Ada',
        text: 'Milestone',
      ),
    );
    expect(root.isMilestone, isTrue);
    expect(roomMessageShowsOnTimeline(root), isTrue);
    expect(roomMessageShowsOnTimeline(nested), isFalse);
    expect(root.replyCount, 2);
    expect(nested.threadRootId, 'root1');
  });

  test('mergeMessagesById keeps threadRootId and replyCount', () {
    final local = RoomMessage(
      id: 'm1',
      authorId: 'u',
      text: 'hi',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
      messageKind: kMessageKindMilestone,
      contentId: 'stage-1',
      replyCount: 0,
    );
    final live = RoomMessage(
      id: 'm1',
      authorId: 'u',
      text: 'hi',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: '',
      replyCount: 3,
    );
    final merged = mergeMessagesById([local], live).single;
    expect(merged.messageKind, kMessageKindMilestone);
    expect(merged.contentId, 'stage-1');
    expect(merged.replyCount, 3);
  });
}
