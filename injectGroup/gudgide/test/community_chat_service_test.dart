import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';

void main() {
  test('default rooms cover UK and NG macro phases', () {
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_launchpad'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_arrival'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_wealth'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_launchpad'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_arrival'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_wealth'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_visas'), isFalse);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_general'), isFalse);
    expect(kDefaultChatRooms.where((r) => r.educationOnly).length, 2);
  });

  test('roomsFor returns only active corridor macro rooms', () {
    final uk = kDefaultChatRooms
        .where((r) => r.corridor == corridorCode(Corridor.uk) && r.active)
        .map((r) => r.id)
        .toList();
    expect(uk, ['uk_launchpad', 'uk_arrival', 'uk_wealth']);
    final ng = kDefaultChatRooms
        .where(
          (r) => r.corridor == corridorCode(Corridor.nigeria) && r.active,
        )
        .map((r) => r.id)
        .toList();
    expect(ng, ['ng_launchpad', 'ng_arrival', 'ng_wealth']);
  });

  test('defaultRoomIdFor maps Journey stages to macro rooms', () {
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

  test('access matrix: home / mentor / read-only', () {
    final launchpad = chatRoomById('uk_launchpad')!;
    final arrival = chatRoomById('uk_arrival')!;
    final wealth = chatRoomById('uk_wealth')!;

    expect(
      roomAccessForStage(userStage: 2, room: launchpad),
      RoomAccess.home,
    );
    expect(
      roomAccessForStage(userStage: 2, room: arrival),
      RoomAccess.readOnly,
    );
    expect(
      roomAccessForStage(userStage: 2, room: wealth),
      RoomAccess.readOnly,
    );
    expect(canWriteToRoom(userStage: 2, room: launchpad), isTrue);
    expect(canWriteToRoom(userStage: 2, room: arrival), isFalse);

    expect(
      roomAccessForStage(userStage: 5, room: launchpad),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 5, room: arrival),
      RoomAccess.home,
    );
    expect(
      roomAccessForStage(userStage: 5, room: wealth),
      RoomAccess.readOnly,
    );
    expect(canWriteToRoom(userStage: 5, room: launchpad), isTrue);
    expect(canWriteToRoom(userStage: 5, room: wealth), isFalse);

    expect(
      roomAccessForStage(userStage: 7, room: launchpad),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 7, room: arrival),
      RoomAccess.mentor,
    );
    expect(
      roomAccessForStage(userStage: 7, room: wealth),
      RoomAccess.home,
    );
    expect(canWriteToRoom(userStage: 7, room: wealth), isTrue);
  });

  test('stageNumberFromId and macroPhaseForStage', () {
    expect(stageNumberFromId('stage-3'), 3);
    expect(stageNumberFromId(null), 1);
    expect(stageNumberFromId('9'), 7);
    expect(macroPhaseForStage(1), MacroPhase.launchpad);
    expect(macroPhaseForStage(4), MacroPhase.arrival);
    expect(macroPhaseForStage(6), MacroPhase.wealth);
  });

  test('resolveRoomId redirects legacy topic rooms to home', () {
    // Mirror CommunityChatService.resolveRoomId without Firebase init.
    String resolve(
      String? roomId, {
      required Corridor corridor,
      int stageNumber = 1,
    }) {
      final home = roomIdForCorridorPhase(
        corridor,
        macroPhaseForStage(stageNumber),
      );
      if (roomId == null || roomId.isEmpty) return home;
      if (kLegacyChatRoomIds.contains(roomId)) return home;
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
      'ng_arrival',
    );
    expect(
      resolve('uk_wealth', corridor: Corridor.uk, stageNumber: 1),
      'uk_wealth',
    );
  });

  test('readOnlyReason and badges', () {
    final arrival = chatRoomById('uk_arrival')!;
    expect(readOnlyReason(arrival), 'Available when you reach Stage 4');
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
}
