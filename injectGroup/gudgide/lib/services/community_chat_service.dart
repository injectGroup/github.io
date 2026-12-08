import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:uuid/uuid.dart';

/// Journey-aligned macro-phase for community rooms (null for Lounge).
enum MacroPhase { launchpad, arrival, wealth }

/// Live room product kind — Lounge + Journey are Plus community rooms;
/// [privateAi] is the Free (and Plus) per-member guide thread.
enum ChatRoomKind { lounge, journey, privateAi }

/// Access relative to the member's Journey stage / plan.
enum RoomAccess {
  /// Current Journey phase — default open room, full write.
  home,

  /// Earlier phase — write allowed for mentorship / reputation.
  mentor,

  /// Later phase — timeline visible, composer disabled (Plus only).
  readOnly,

  /// Free member — room stays in the picker for unread, transcript locked.
  plusRequired,
}

/// Soft-disabled legacy topic rooms (no message migration).
/// Lounge ids `uk_general` / `ng_general` are live again — not listed here.
const kLegacyChatRoomIds = <String>{
  'uk_visas',
  'uk_housing',
  'uk_healthcare',
};

/// Seeded lounge + Journey macro rooms (docs/design/chat-macro-phases.md).
/// Lounge picker sentinel before the member uid is known; prefer [privateAiRoomIdFor].
const kPrivateAiChatId = '__private_ai__';

/// Firestore Private AI room id for a member (`pai_{uid}`).
String privateAiRoomIdFor(String uid) => 'pai_$uid';

final _privateAiRoomIdRe = RegExp(r'^pai_[A-Za-z0-9]+$');

/// True for Lounge Private AI (sentinel or `pai_{uid}`).
bool isPrivateAiRoomId(String? roomId) {
  if (roomId == null || roomId.isEmpty) return false;
  if (roomId == kPrivateAiChatId) return true;
  return _privateAiRoomIdRe.hasMatch(roomId);
}

/// Owner uid from `pai_{uid}`; null when not a private AI room id.
String? privateAiOwnerUid(String? roomId) {
  if (roomId == null || !_privateAiRoomIdRe.hasMatch(roomId)) return null;
  return roomId.substring(4);
}

/// Private AI welcome — wording is product-stable; do not rewrite casually.
/// Keep in sync with [PRIVATE_AI_INTRO_TEXT] in Cloud Functions `index.js`.
const kPrivateAiIntroText =
    'This is your private chat with me — only you see it. '
    'Nothing here is posted to the Community Lounge. '
    'Like every gudgide AI guide, I can help with everything you can do in '
    'the app — Journey, Discover, Workspace, Profile, membership, and more. '
    'Prefer documents for leases so Stage 3 written-terms AI can review them '
    'in Journey chat. Turn AI app help off in Settings any time. Ask for '
    'anything you are trying to do.';

const kDefaultChatRooms = <ChatRoomInfo>[
  ChatRoomInfo(
    id: 'uk_general',
    corridor: 'UK',
    topic: 'general',
    title: 'UK · Community Lounge',
    kind: ChatRoomKind.lounge,
    stageMin: 1,
    stageMax: 7,
  ),
  ChatRoomInfo(
    id: 'uk_launchpad',
    corridor: 'UK',
    topic: 'launchpad',
    title: 'UK · The Launchpad',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.launchpad,
    stageMin: 1,
    stageMax: 3,
  ),
  ChatRoomInfo(
    id: 'uk_arrival',
    corridor: 'UK',
    topic: 'arrival',
    title: 'UK · Arrival & Settlement',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.arrival,
    stageMin: 4,
    stageMax: 5,
  ),
  ChatRoomInfo(
    id: 'uk_wealth',
    corridor: 'UK',
    topic: 'wealth',
    title: 'UK · Diaspora Wealth',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.wealth,
    stageMin: 6,
    stageMax: 7,
    educationOnly: true,
  ),
  ChatRoomInfo(
    id: 'ng_general',
    corridor: 'NG',
    topic: 'general',
    title: 'Nigeria · Community Lounge',
    kind: ChatRoomKind.lounge,
    stageMin: 1,
    stageMax: 7,
  ),
  ChatRoomInfo(
    id: 'ng_launchpad',
    corridor: 'NG',
    topic: 'launchpad',
    title: 'Nigeria · The Launchpad',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.launchpad,
    stageMin: 1,
    stageMax: 3,
  ),
  ChatRoomInfo(
    id: 'ng_arrival',
    corridor: 'NG',
    topic: 'arrival',
    title: 'Nigeria · Arrival & Settlement',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.arrival,
    stageMin: 4,
    stageMax: 5,
  ),
  ChatRoomInfo(
    id: 'ng_wealth',
    corridor: 'NG',
    topic: 'wealth',
    title: 'Nigeria · Diaspora Wealth',
    kind: ChatRoomKind.journey,
    macroPhase: MacroPhase.wealth,
    stageMin: 6,
    stageMax: 7,
    educationOnly: true,
  ),
];

class ChatRoomInfo {
  const ChatRoomInfo({
    required this.id,
    required this.corridor,
    required this.topic,
    required this.title,
    required this.kind,
    required this.stageMin,
    required this.stageMax,
    this.macroPhase,
    this.educationOnly = false,
    this.active = true,
  });

  final String id;
  final String corridor;
  final String topic;
  final String title;
  final ChatRoomKind kind;
  final MacroPhase? macroPhase;
  final int stageMin;
  final int stageMax;
  final bool educationOnly;
  final bool active;

  bool get isLounge => kind == ChatRoomKind.lounge;
  bool get isJourney => kind == ChatRoomKind.journey;
  bool get isPrivateAi => kind == ChatRoomKind.privateAi;
}

/// Synthetic room info for a member's Private AI thread.
ChatRoomInfo privateAiRoomInfo({
  required String roomId,
  required String corridor,
}) {
  return ChatRoomInfo(
    id: roomId,
    corridor: corridor,
    topic: 'private_ai',
    title: 'Private AI',
    kind: ChatRoomKind.privateAi,
    stageMin: 1,
    stageMax: 7,
  );
}

/// Parse `stage-N` (or bare digit) → 1..7; unknown → 1.
int stageNumberFromId(String? stageId) {
  if (stageId == null || stageId.trim().isEmpty) return 1;
  final raw = stageId.trim().toLowerCase();
  final match = RegExp(r'(\d+)').firstMatch(raw);
  if (match == null) return 1;
  final n = int.tryParse(match.group(1)!) ?? 1;
  if (n < 1) return 1;
  if (n > 7) return 7;
  return n;
}

/// Journey stage used for chat home / access: active → onboarding pin → stage-1.
String? effectiveJourneyStageId(SessionState session) =>
    session.journey?.activeStageId ?? session.journeyEntryStageId;

/// Numeric form of [effectiveJourneyStageId] (1–7).
int effectiveJourneyStageNumber(SessionState session) =>
    stageNumberFromId(effectiveJourneyStageId(session));

MacroPhase macroPhaseForStage(int stageNumber) {
  final n = stageNumber.clamp(1, 7);
  if (n <= 3) return MacroPhase.launchpad;
  if (n <= 5) return MacroPhase.arrival;
  return MacroPhase.wealth;
}

String corridorCode(Corridor corridor) =>
    corridor == Corridor.nigeria ? 'NG' : 'UK';

String roomIdForCorridorPhase(Corridor corridor, MacroPhase phase) {
  final prefix = corridor == Corridor.nigeria ? 'ng' : 'uk';
  return '${prefix}_${phase.name}';
}

String loungeRoomIdFor(Corridor corridor) =>
    corridor == Corridor.nigeria ? 'ng_general' : 'uk_general';

/// Chat room for a stage-win celebration.
///
/// Plus → Journey macro room for that stage. Free → Private AI (community
/// rooms are Plus to open and post).
String stageWinRoomIdFor({
  required Corridor corridor,
  required int stageNumber,
  required bool isPlus,
}) {
  if (!isPlus) return kPrivateAiChatId;
  return roomIdForCorridorPhase(corridor, macroPhaseForStage(stageNumber));
}

ChatRoomInfo? chatRoomById(String roomId, {String corridor = 'UK'}) {
  if (isPrivateAiRoomId(roomId) && roomId != kPrivateAiChatId) {
    return privateAiRoomInfo(roomId: roomId, corridor: corridor);
  }
  for (final r in kDefaultChatRooms) {
    if (r.id == roomId) return r;
  }
  return null;
}

/// Write / open policy for Lounge vs Journey vs Private AI.
///
/// Free: Private AI only (community rooms stay listed for unread).
/// Plus Lounge: always write. Plus Journey: stage ≥ stageMin for home/mentor.
/// Why [isStaff]: ops dual-hat may write every community room even when the
/// staffer's personal Journey stage is below room stageMin (mirrors rules).
RoomAccess roomAccessForStage({
  required int userStage,
  required ChatRoomInfo room,
  required bool isPlus,
  bool isStaff = false,
}) {
  if (room.isPrivateAi) return RoomAccess.home;
  if (!isPlus) return RoomAccess.plusRequired;
  if (room.isLounge) return RoomAccess.home;
  // Why: staff support/moderation across Arrival + Wealth without advancing
  // their own member Journey. Ordinary Plus keeps aspirational read-only.
  if (isStaff) return RoomAccess.home;
  final stage = userStage.clamp(1, 7);
  if (stage < room.stageMin) return RoomAccess.readOnly;
  if (stage > room.stageMax) return RoomAccess.mentor;
  return RoomAccess.home;
}

bool canWriteToRoom({
  required int userStage,
  required ChatRoomInfo room,
  required bool isPlus,
  bool isStaff = false,
}) {
  final access = roomAccessForStage(
    userStage: userStage,
    room: room,
    isPlus: isPlus,
    isStaff: isStaff,
  );
  return access == RoomAccess.home || access == RoomAccess.mentor;
}

/// Whether the member may load the community transcript (not just the tile).
bool canOpenCommunityTranscript({
  required ChatRoomInfo room,
  required bool isPlus,
}) {
  if (room.isPrivateAi) return true;
  return isPlus;
}

String roomAccessBadge(RoomAccess access) {
  switch (access) {
    case RoomAccess.home:
      return 'Home';
    case RoomAccess.mentor:
      return 'Mentor';
    case RoomAccess.readOnly:
      return 'Read-only';
    case RoomAccess.plusRequired:
      return 'Plus';
  }
}

String readOnlyReason(ChatRoomInfo room, {required bool isPlus}) {
  if (!isPlus) {
    return room.isLounge
        ? 'Community Lounge is part of gudgide Plus'
        : 'Journey chat rooms are part of gudgide Plus';
  }
  if (room.isLounge) return 'Community Lounge is temporarily unavailable';
  return 'Available when you reach Stage ${room.stageMin}';
}

/// Author nametag denormalised onto each message for cheap chat reads.
class AuthorNametag {
  const AuthorNametag({
    required this.displayName,
    this.photoUrl = '',
    this.level = 1,
    this.tier = ReputationTier.member,
    this.trustScore = 0,
    this.helpfulCount = 0,
    this.aiVerifiedCount = 0,
    this.topBadge,
  });

  final String displayName;
  final String photoUrl;
  final int level;
  final ReputationTier tier;
  final double trustScore;
  final int helpfulCount;
  final int aiVerifiedCount;
  final String? topBadge;

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'photoUrl': photoUrl,
    'level': level,
    'tier': tier.name,
    'trustScore': trustScore,
    'helpfulCount': helpfulCount,
    'aiVerifiedCount': aiVerifiedCount,
    if (topBadge != null) 'topBadge': topBadge,
  };

  factory AuthorNametag.fromMap(Map<String, dynamic>? data) {
    if (data == null) {
      return const AuthorNametag(displayName: 'Member');
    }
    return AuthorNametag(
      displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : 'Member',
      photoUrl: (data['photoUrl'] as String?) ?? '',
      level: (data['level'] as num?)?.toInt() ?? 1,
      tier: parseReputationTier(data['tier'] as String?),
      trustScore: (data['trustScore'] as num?)?.toDouble() ?? 0,
      helpfulCount: (data['helpfulCount'] as num?)?.toInt() ?? 0,
      aiVerifiedCount: (data['aiVerifiedCount'] as num?)?.toInt() ?? 0,
      topBadge: data['topBadge'] as String?,
    );
  }

  String get guideLabel {
    final tierLabel = reputationTierLabel(tier);
    if (tier == ReputationTier.member) {
      return 'Level $level Guide';
    }
    return 'Level $level · $tierLabel';
  }
}

/// Line under a sender's name: guide level, top badge and Trust Score.
///
/// Why: an author's app writes its own nametag, so for another member's message
/// the level / badge / trust only count once the server stamped it
/// ([RoomMessage.nametagVerified]). Until then the name shows alone rather than
/// a claim a modified app could have made up. AI lines are written by
/// Functions, and [isMine] is the viewer's own device, so both are trusted.
String nametagMetaLine(RoomMessage message, {required bool isMine}) {
  final tag = message.nametag;
  final isAi = message.fromAi || message.isSystem;
  if (tag == null) return isAi ? 'AI' : '';
  if (!isAi && !isMine && !message.nametagVerified) return '';
  final trustLabel = formatTrustDisplay(
    trustScore: tag.trustScore,
    helpfulCount: tag.helpfulCount,
    aiVerifiedCount: tag.aiVerifiedCount,
  );
  final trustSuffix = trustDisplayIsBuilding(trustLabel)
      ? ' · Trust Building'
      : ' · Trust $trustLabel%';
  return '${tag.guideLabel}'
      '${tag.topBadge != null ? ' · ${tag.topBadge}' : ''}'
      '$trustSuffix';
}

/// One chat message to open and highlight (from a reply alert).
class ChatMessageTarget {
  const ChatMessageTarget({
    required this.roomId,
    this.messageId,
  });

  final String roomId;

  /// When null, Chat only switches to [roomId] (OS unread bump).
  final String? messageId;
}

/// Pending "open this message" request. Set by the notifications screen just
/// before it routes to Chat; consumed by [ChatScreen] once it is ready.
///
/// Why a notifier: the Chat tab may already be mounted in the shell's
/// IndexedStack, so a route argument would never reach it.
abstract final class ChatFocus {
  static final ValueNotifier<ChatMessageTarget?> pending =
      ValueNotifier<ChatMessageTarget?>(null);
}

/// Quote of the message a reply answers, denormalised so the bubble renders
/// without fetching the parent (which may sit outside the loaded page).
class ReplyRef {
  const ReplyRef({
    required this.messageId,
    required this.authorId,
    required this.authorName,
    required this.text,
  });

  /// Quote length stored on the message; keeps docs small.
  static const snippetMax = 140;

  final String messageId;
  final String authorId;
  final String authorName;
  final String text;

  factory ReplyRef.fromMessage(RoomMessage m) {
    final flat = m.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return ReplyRef(
      messageId: m.id,
      authorId: m.authorId,
      authorName: m.nametag?.displayName ?? 'Member',
      text: flat.length <= snippetMax
          ? flat
          : '${flat.substring(0, snippetMax - 1).trimRight()}…',
    );
  }

  static ReplyRef? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['messageId']?.toString().trim() ?? '';
    if (id.isEmpty) return null;
    return ReplyRef(
      messageId: id,
      authorId: raw['authorId']?.toString() ?? '',
      authorName: raw['authorName']?.toString().trim().isNotEmpty == true
          ? raw['authorName'].toString().trim()
          : 'Member',
      text: raw['text']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
    'messageId': messageId,
    'authorId': authorId,
    'authorName': authorName,
    'text': text,
  };
}

/// True when the bubble belongs on the guide/team side (left), away from
/// ordinary members.
///
/// Why: AI + staff/superAdmin share one lane so customers stay visually
/// separate. [viewerIsStaff] covers the author's own unstamped optimistic
/// send and legacy messages that predate server `fromStaff`.
bool roomMessageIsTeamLane(
  RoomMessage message, {
  required bool isMine,
  bool viewerIsStaff = false,
}) {
  if (message.fromAi || message.isSystem || message.fromStaff) return true;
  return isMine && viewerIsStaff;
}

/// Client-writable [RoomMessage.messageKind] for Journey stage-win roots.
const kMessageKindMilestone = 'milestone';

/// Max attachments stamped on one Tier-1 chat message (v1 = single image).
const kMaxChatMediaItems = 1;

/// Allowed image content types for [ChatMediaItem] (no video in v1).
const kAllowedChatMediaContentTypes = <String>{
  'image/jpeg',
  'image/png',
  'image/webp',
};

/// Soft cap after client compress — rejects oversized client stamps.
const kMaxChatMediaBytes = 400 * 1024;

/// True when the message belongs on the main room timeline (not nested in a
/// one-level thread sheet).
bool roomMessageShowsOnTimeline(RoomMessage message) {
  final root = message.threadRootId?.trim() ?? '';
  return root.isEmpty;
}

/// One Tier-1 chat image on a room message (`docs/design/chat-data-tiers.md`).
///
/// Why [downloadUrl]: Storage ACL is owner-only under `users/{uid}/…`, so peers
/// render via the tokenized HTTPS URL stamped at upload time.
class ChatMediaItem {
  const ChatMediaItem({
    required this.storagePath,
    required this.contentType,
    required this.bytes,
    required this.downloadUrl,
    this.width,
    this.height,
  });

  final String storagePath;
  final String contentType;
  final int bytes;
  final String downloadUrl;
  final int? width;
  final int? height;

  Map<String, dynamic> toMap() => {
        'storagePath': storagePath,
        'contentType': contentType,
        'bytes': bytes,
        'downloadUrl': downloadUrl,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      };

  static ChatMediaItem? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = raw['storagePath']?.toString().trim() ?? '';
    final type = raw['contentType']?.toString().trim().toLowerCase() ?? '';
    final url = raw['downloadUrl']?.toString().trim() ?? '';
    final size = (raw['bytes'] as num?)?.toInt() ?? 0;
    if (path.isEmpty || type.isEmpty || url.isEmpty || size <= 0) return null;
    if (!url.startsWith('https://') && !url.startsWith('http://')) return null;
    return ChatMediaItem(
      storagePath: path,
      contentType: type,
      bytes: size,
      downloadUrl: url,
      width: (raw['width'] as num?)?.toInt(),
      height: (raw['height'] as num?)?.toInt(),
    );
  }

  static List<ChatMediaItem> listFromRaw(Object? raw) {
    if (raw is! List) return const [];
    final out = <ChatMediaItem>[];
    for (final item in raw) {
      final parsed = fromMap(item);
      if (parsed == null) continue;
      out.add(parsed);
      if (out.length >= kMaxChatMediaItems) break;
    }
    return List.unmodifiable(out);
  }
}

/// Validates client media before Firestore create — drops invalid rows.
List<ChatMediaItem> sanitizeChatMediaForWrite(
  Iterable<ChatMediaItem> media, {
  required String authorUid,
}) {
  final uid = authorUid.trim();
  if (uid.isEmpty) return const [];
  final prefix = 'users/$uid/chatMedia/';
  final out = <ChatMediaItem>[];
  for (final item in media) {
    final path = item.storagePath.trim();
    final type = item.contentType.trim().toLowerCase();
    final url = item.downloadUrl.trim();
    if (!path.startsWith(prefix)) continue;
    if (path.contains('..') || path.length > 400) continue;
    if (!kAllowedChatMediaContentTypes.contains(type)) continue;
    if (item.bytes <= 0 || item.bytes > kMaxChatMediaBytes) continue;
    if (!url.startsWith('https://') && !url.startsWith('http://')) continue;
    if (url.length > 2000) continue;
    out.add(
      ChatMediaItem(
        storagePath: path,
        contentType: type,
        bytes: item.bytes,
        downloadUrl: url,
        width: item.width,
        height: item.height,
      ),
    );
    if (out.length >= kMaxChatMediaItems) break;
  }
  return List.unmodifiable(out);
}

class RoomMessage {
  RoomMessage({
    required this.id,
    required this.authorId,
    required this.text,
    required this.createdAt,
    required this.status,
    required this.clientId,
    this.nametag,
    this.nametagVerified = false,
    this.fromAi = false,
    this.isSystem = false,
    this.fromStaff = false,
    this.helpfulCount = 0,
    this.verifiedCount = 0,
    this.aiNote,
    this.priority = false,
    this.citations = const [],
    this.appActions = const [],
    this.replyTo,
    this.cautionAcknowledged = false,
    this.cautionKind,
    this.messageKind,
    this.contentId,
    this.threadRootId,
    this.replyCount = 0,
    this.media = const [],
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime createdAt;
  final String status;
  final String clientId;
  final AuthorNametag? nametag;

  /// True once the server rebuilt [nametag] from the author's own data
  /// (`stampMessageNametag`). Until then level / tier / trust / badge are only
  /// what the author's app claimed and must not be shown as fact.
  final bool nametagVerified;
  final bool fromAi;
  final bool isSystem;

  /// Server-stamped when the author has staff / superAdmin (clients must not
  /// claim this — same integrity pattern as [fromAi]).
  final bool fromStaff;
  final int helpfulCount;
  final int verifiedCount;
  final String? aiNote;
  final bool priority;

  /// Server kind for AI broadcasts — e.g. `diaspora_brief` (Lounge news opener).
  /// Client may also set [kMessageKindMilestone] for Journey stage-win roots.
  final String? messageKind;

  /// Shared id when [messageKind] is a dual-written diaspora brief, or Journey
  /// stage id when [messageKind] is [kMessageKindMilestone].
  final String? contentId;

  /// When set, this message is a one-level thread reply under that root id and
  /// must not appear on the main room timeline.
  final String? threadRootId;

  /// Functions-owned count of thread replies under this root (never forged).
  final int replyCount;

  /// Tier-1 image attachments (v1: at most one). Empty for text-only.
  final List<ChatMediaItem> media;

  /// Staff-approved diaspora discussion brief in Community Lounge.
  bool get isDiasporaBrief => messageKind == 'diaspora_brief';

  /// Journey stage-win celebration root (mission-shaped UGC).
  bool get isMilestone => messageKind == kMessageKindMilestone;

  /// Official sources shown inside the AI bubble (persisted on room docs).
  final List<Map<String, String>> citations;

  /// In-app deep links (`target` / `label`) from the AI guide.
  final List<Map<String, String>> appActions;

  /// Set when this message is a direct reply to another message.
  final ReplyRef? replyTo;

  /// Member saw the red caution gate and chose Send anyway for a soft-risk draft.
  final bool cautionAcknowledged;

  /// Stable kind id from [MessageCautionKind] when [cautionAcknowledged] is true.
  final String? cautionKind;

  bool get isActive => status == 'active';

  bool get isLocalOptimistic => id.startsWith('local-');

  /// Soft-risk send that should render as a red bubble.
  bool get isCautionMarked => cautionAcknowledged && !fromAi && !isSystem;

  factory RoomMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final created = d['createdAt'];
    DateTime at;
    if (created is Timestamp) {
      at = created.toDate();
    } else {
      at = DateTime.now();
    }
    final nametagRaw = d['authorNametag'];
    final citations = <Map<String, String>>[];
    final rawCites = d['citations'];
    if (rawCites is List) {
      for (final c in rawCites) {
        if (c is! Map) continue;
        final title = c['title']?.toString() ?? 'Source';
        final url = c['url']?.toString() ?? '';
        if (url.isEmpty) continue;
        citations.add({'title': title, 'url': url});
      }
    }
    final appActions = <Map<String, String>>[];
    final rawApp = d['appActions'];
    if (rawApp is List) {
      for (final a in rawApp) {
        if (a is! Map) continue;
        final target = a['target']?.toString().trim() ?? '';
        if (target.isEmpty) continue;
        final label = a['label']?.toString().trim() ?? '';
        appActions.add({
          'target': target,
          if (label.isNotEmpty) 'label': label,
        });
      }
    }
    final kindRaw = d['messageKind']?.toString().trim();
    final contentRaw = d['contentId']?.toString().trim();
    final threadRootRaw = d['threadRootId']?.toString().trim();
    return RoomMessage(
      id: doc.id,
      authorId: (d['authorId'] as String?) ?? '',
      text: (d['text'] as String?) ?? '',
      createdAt: at,
      status: (d['status'] as String?) ?? 'active',
      clientId: (d['clientId'] as String?) ?? '',
      nametag: nametagRaw is Map
          ? AuthorNametag.fromMap(Map<String, dynamic>.from(nametagRaw))
          : null,
      nametagVerified: d['nametagVerified'] == true,
      fromAi: d['fromAi'] == true,
      isSystem: d['isSystem'] == true,
      fromStaff: d['fromStaff'] == true,
      helpfulCount: (d['helpfulCount'] as num?)?.toInt() ?? 0,
      verifiedCount: (d['verifiedCount'] as num?)?.toInt() ?? 0,
      aiNote: d['aiNote'] as String?,
      priority: d['priority'] == true,
      citations: citations,
      appActions: appActions,
      replyTo: ReplyRef.fromMap(d['replyTo']),
      cautionAcknowledged: d['cautionAcknowledged'] == true,
      messageKind: (kindRaw == null || kindRaw.isEmpty) ? null : kindRaw,
      contentId: (contentRaw == null || contentRaw.isEmpty) ? null : contentRaw,
      threadRootId:
          (threadRootRaw == null || threadRootRaw.isEmpty) ? null : threadRootRaw,
      replyCount: (d['replyCount'] as num?)?.toInt() ?? 0,
      cautionKind: d['cautionKind'] as String?,
      media: ChatMediaItem.listFromRaw(d['media']),
    );
  }
}

/// Firestore Tier 1 community chat + reputation reaction callables.
class CommunityChatService {
  CommunityChatService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  final _uuid = const Uuid();

  static const pageSize = 30;

  /// Shared across ChatScreen remounts so leave/return does not flash empty
  /// while Firestore reload runs (design: cache-first pagination).
  static final Map<String, List<RoomMessage>> _pageCache = {};

  List<RoomMessage>? cachedPage(String roomId) => _pageCache[roomId];

  void putCache(String roomId, List<RoomMessage> messages) {
    _pageCache[roomId] = List<RoomMessage>.from(messages);
  }

  void upsertCached(String roomId, RoomMessage message) {
    putCache(roomId, mergeMessagesById(_pageCache[roomId] ?? [], message));
  }

  /// Soft-default room: Free → Private AI; Plus → Journey home phase.
  ///
  /// Why [isPlus] defaults to false: App Store / Free is the common path;
  /// callers that know Plus must pass `isPlus: true` explicitly.
  /// Free returns [kPrivateAiChatId] — resolve to `pai_{uid}` before load.
  String defaultRoomIdFor(
    Corridor corridor, {
    int stageNumber = 1,
    bool isPlus = false,
  }) {
    if (!isPlus) return kPrivateAiChatId;
    final phase = macroPhaseForStage(stageNumber);
    return roomIdForCorridorPhase(corridor, phase);
  }

  /// Active Lounge + Journey rooms for the corridor (picker + unread).
  ///
  /// Free and Plus share the same visible catalog so Free still sees unread
  /// badges; [isPlus] is reserved for call-site consistency (open/write gates
  /// live in [roomAccessForStage] / [canOpenCommunityTranscript]).
  List<ChatRoomInfo> roomsFor(Corridor corridor, {required bool isPlus}) {
    final code = corridorCode(corridor);
    final rooms = kDefaultChatRooms
        .where((r) => r.corridor == code && r.active)
        .toList(growable: false);
    return isPlus || !isPlus ? rooms : const <ChatRoomInfo>[];
  }

  /// Redirect soft-disabled / unknown ids to the soft-default home.
  ///
  /// Free may keep a Lounge/Journey id so the UI can show the Plus notice
  /// without bouncing them away from the tile they tapped.
  String resolveRoomId(
    String? roomId, {
    required Corridor corridor,
    int stageNumber = 1,
    bool isPlus = false,
  }) {
    final home = defaultRoomIdFor(
      corridor,
      stageNumber: stageNumber,
      isPlus: isPlus,
    );
    if (roomId == null || roomId.isEmpty) return home;
    if (roomId == kPrivateAiChatId) return home;
    if (kLegacyChatRoomIds.contains(roomId)) return home;
    // Why: Private AI is per-member — never redirect to Lounge/Journey home.
    if (isPrivateAiRoomId(roomId)) {
      return roomId;
    }
    final info = chatRoomById(roomId, corridor: corridorCode(corridor));
    if (info == null || !info.active) return home;
    if (info.corridor != corridorCode(corridor)) return home;
    return info.id;
  }

  /// Ensures seed rooms exist (Admin SDK via callable).
  Future<void> ensureRooms() async {
    if (_auth.currentUser == null) return;
    try {
      await _functions
          .httpsCallable('ensureChatRooms')
          .call(<String, dynamic>{});
    } catch (e) {
      // Why: chat still works if rooms were seeded earlier; surface only in debug.
      assert(() {
        // ignore: avoid_print
        print('ensureChatRooms failed: $e');
        return true;
      }());
    }
  }

  /// Session memo for the signed-in member's Private AI room (skip callable).
  String? _memoPrivateAiRoomId;
  String? _memoPrivateAiOwnerUid;

  /// Creates `pai_{uid}` (owner or staff) and upserts the Private AI intro.
  Future<String> ensurePrivateAiRoom({
    String? ownerUid,
    String corridor = 'UK',
  }) async {
    final me = _auth.currentUser?.uid;
    if (me == null) throw StateError('Sign in required');
    final target = (ownerUid == null || ownerUid.trim().isEmpty)
        ? me
        : ownerUid.trim();
    // Why: Free soft-defaults to Private AI; hop Lounge↔Private must not await
    // ensurePrivateAiRoom on every switch after the first success this session.
    if (target == me &&
        _memoPrivateAiOwnerUid == me &&
        _memoPrivateAiRoomId != null &&
        _memoPrivateAiRoomId!.isNotEmpty) {
      return _memoPrivateAiRoomId!;
    }
    final result = await _functions.httpsCallable('ensurePrivateAiRoom').call(
      <String, dynamic>{
        'ownerUid': target,
        'corridor': corridor,
      },
    );
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    final roomId = data['roomId']?.toString().trim();
    final resolved =
        (roomId == null || roomId.isEmpty) ? privateAiRoomIdFor(target) : roomId;
    if (target == me) {
      _memoPrivateAiOwnerUid = me;
      _memoPrivateAiRoomId = resolved;
    }
    return resolved;
  }

  AuthorNametag nametagFromSession(SessionState session) {
    final p = session.profile;
    final rep = p.reputation;
    final name = p.fullLegalName.trim().isEmpty
        ? (p.email.trim().isEmpty ? 'Member' : p.email.split('@').first)
        : p.fullLegalName.trim();
    final honour = honourBadgeIds(
      journeyBadges: session.badges,
      reputationBadgeIds: p.reputationBadgeIds,
    );
    // Prefer the newest honour medal for the nametag highlight.
    final top = honour.isNotEmpty
        ? honour.last
        : (p.pinnedBadgeIds.isNotEmpty
            ? p.pinnedBadgeIds.first
            : rep.topBadgeId);
    final photo = p.profilePhotoUrl.trim();
    final durablePhoto =
        photo.startsWith('https://') || photo.startsWith('http://')
        ? photo
        : '';
    return AuthorNametag(
      displayName: name,
      photoUrl: durablePhoto,
      level: rep.level,
      tier: rep.tier,
      trustScore: rep.trustScore,
      topBadge: top,
    );
  }

  /// Writes to Firestore Tier 1 and updates [_pageCache]. Returns the new doc id.
  ///
  /// [messageKind] from the client may only be [kMessageKindMilestone] (rules
  /// enforce). [threadRootId] nests the message under a one-level thread.
  Future<RoomMessage> sendMessage({
    required String roomId,
    required String text,
    required SessionState session,
    ChatRoomInfo? room,
    bool priority = false,
    ReplyRef? replyTo,
    List<String> mentions = const [],
    bool cautionAcknowledged = false,
    String? cautionKind,
    String? messageKind,
    String? contentId,
    String? threadRootId,
    List<ChatMediaItem> media = const [],
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in required');
    }
    // Why: soft-deleted accounts stay authenticated until logout; block posts.
    if (session.isScheduledForDeletion) {
      throw StateError('Account is scheduled for deletion');
    }
    ChatRoomInfo? info = room ??
        chatRoomById(
          roomId,
          corridor: corridorCode(session.corridor),
        );
    if (info == null || !info.active) {
      throw StateError('This chat room is no longer available');
    }
    final userStage = effectiveJourneyStageNumber(session);
    final authorIsStaffPreview = session.roles.contains('staff') ||
        session.roles.contains('superAdmin');
    final journeyOk = canAccessJourneyChatRooms(
      session.profile,
      roles: session.roles,
    );
    // Why: staff may reply in any member's Private AI; members only their own.
    final privateAiOk = info.isPrivateAi &&
        (authorIsStaffPreview ||
            privateAiOwnerUid(roomId) == uid ||
            roomId == privateAiRoomIdFor(uid));
    if (!privateAiOk &&
        !canWriteToRoom(
          userStage: userStage,
          room: info,
          isPlus: journeyOk,
          isStaff: authorIsStaffPreview,
        )) {
      throw StateError(readOnlyReason(info, isPlus: journeyOk));
    }
    final safeMedia = sanitizeChatMediaForWrite(media, authorUid: uid);
    final trimmed = text.trim();
    // Why: Tier-1 allows media-only messages (empty text) when media is present.
    if (trimmed.isEmpty && safeMedia.isEmpty) {
      throw StateError('Message is empty');
    }
    final clientId = _uuid.v4();
    final now = DateTime.now().toUtc();
    final expireAt = now.add(const Duration(days: 30));
    final nametag = nametagFromSession(session);
    final silverPriority =
        priority || session.profile.reputation.tier != ReputationTier.member;
    // Why: optimistic lane only — Firestore create must keep fromStaff false;
    // stampMessageNametag sets the real value from users/{uid}.roles.
    final authorIsStaff = authorIsStaffPreview;

    // Why: uid list (not handles) so Functions can alert without re-resolving
    // display names. Capped + self/guide stripped by resolveMentionUids.
    final mentionUids = <String>[];
    final seenMention = <String>{};
    for (final raw in mentions) {
      final id = raw.trim();
      if (id.isEmpty || id == uid || id.contains('/') || id.length > 128) {
        continue;
      }
      if (!seenMention.add(id)) continue;
      mentionUids.add(id);
      if (mentionUids.length >= 5) break;
    }

    // Why: only milestone is client-writable; server kinds stay Admin-only.
    final kind = messageKind?.trim();
    final safeKind = kind == kMessageKindMilestone ? kMessageKindMilestone : null;
    final safeContent = contentId?.trim();
    final safeThreadRoot = threadRootId?.trim();
    final threadRootOk = safeThreadRoot != null &&
        safeThreadRoot.isNotEmpty &&
        !safeThreadRoot.contains('/') &&
        safeThreadRoot.length <= 120;

    final ref = await _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .add({
          'authorId': uid,
          'text': trimmed,
          'createdAt': FieldValue.serverTimestamp(),
          'expireAt': Timestamp.fromDate(expireAt),
          'status': 'active',
          'clientId': clientId,
          'corridor': info.corridor,
          'topic': info.topic,
          'authorNametag': nametag.toMap(),
          'fromAi': false,
          'isSystem': false,
          'fromStaff': false,
          'helpfulCount': 0,
          'verifiedCount': 0,
          // Why: Functions own increments; clients may only seed zero.
          'replyCount': 0,
          'priority': silverPriority,
          if (replyTo != null) 'replyTo': replyTo.toMap(),
          if (mentionUids.isNotEmpty) 'mentions': mentionUids,
          // Why: client-stamped after the red caution gate; staff can see the
          // member acknowledged risk. Not in the Functions-owned deny list.
          if (cautionAcknowledged) 'cautionAcknowledged': true,
          if (cautionAcknowledged &&
              cautionKind != null &&
              cautionKind.trim().isNotEmpty)
            'cautionKind': cautionKind.trim(),
          if (safeKind != null) 'messageKind': safeKind,
          if (safeKind != null &&
              safeContent != null &&
              safeContent.isNotEmpty)
            'contentId': safeContent,
          if (threadRootOk) 'threadRootId': safeThreadRoot,
          if (safeMedia.isNotEmpty)
            'media': safeMedia.map((m) => m.toMap()).toList(growable: false),
        });

    // Why: local cache + UI must not wait solely on the live tail query, which
    // can miss a beat when serverTimestamp is still resolving.
    final local = RoomMessage(
      id: ref.id,
      authorId: uid,
      text: trimmed,
      createdAt: now,
      status: 'active',
      clientId: clientId,
      nametag: nametag,
      fromStaff: authorIsStaff,
      priority: silverPriority,
      replyTo: replyTo,
      cautionAcknowledged: cautionAcknowledged,
      cautionKind: cautionAcknowledged ? cautionKind : null,
      messageKind: safeKind,
      contentId: safeKind != null &&
              safeContent != null &&
              safeContent.isNotEmpty
          ? safeContent
          : null,
      threadRootId: threadRootOk ? safeThreadRoot : null,
      replyCount: 0,
      media: safeMedia,
    );
    upsertCached(roomId, local);
    return local;
  }

  /// Active replies under a thread root, oldest-first (for the thread sheet).
  Stream<List<RoomMessage>> watchThreadReplies(
    String roomId,
    String threadRootId,
  ) {
    final root = threadRootId.trim();
    return _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .where('threadRootId', isEqualTo: root)
        .orderBy('createdAt', descending: false)
        .limit(pageSize)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(RoomMessage.fromDoc)
              .where((m) => m.isActive)
              .toList(),
        );
  }

  /// Newest-first page; merges into [_pageCache].
  Future<List<RoomMessage>> loadRecent(String roomId) async {
    final snap = await _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(pageSize)
        .get();
    final messages = snap.docs
        .map((d) => RoomMessage.fromDoc(d))
        .where((m) => m.isActive)
        .toList();
    putCache(roomId, messages);
    return messages;
  }

  /// One message by id, or null when it was removed or no longer exists.
  /// Used when a reply alert points at a message outside the newest page.
  Future<RoomMessage?> loadMessage(String roomId, String messageId) async {
    final snap = await _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .doc(messageId)
        .get();
    if (!snap.exists) return null;
    final message = RoomMessage.fromDoc(snap);
    return message.isActive ? message : null;
  }

  Future<List<RoomMessage>> loadOlder(
    String roomId, {
    required RoomMessage before,
  }) async {
    final snap = await _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .startAfter([Timestamp.fromDate(before.createdAt)])
        .limit(pageSize)
        .get();
    final older = snap.docs
        .map((d) => RoomMessage.fromDoc(d))
        .where((m) => m.isActive)
        .toList();
    final existing = _pageCache[roomId] ?? [];
    final merged = [...existing, ...older];
    // Dedupe by id
    final seen = <String>{};
    final unique = <RoomMessage>[];
    for (final m in merged) {
      if (seen.add(m.id)) unique.add(m);
    }
    putCache(roomId, unique);
    return unique;
  }

  /// Live tail: messages at/after [since] (dedupe by id in the UI).
  ///
  /// Uses a 2s skew so serverTimestamp resolution and clock drift do not drop
  /// the message the user just sent.
  Stream<List<RoomMessage>> watchNew(String roomId, {DateTime? since}) {
    Query<Map<String, dynamic>> q = _db
        .collection('chatRooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAt', descending: false);
    if (since != null) {
      final skew = since.subtract(const Duration(seconds: 2));
      q = q.where(
        'createdAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(skew),
      );
    }
    return q.snapshots().map((snap) {
      return snap.docs
          .map((d) => RoomMessage.fromDoc(d))
          .where((m) => m.isActive)
          .toList();
    });
  }

  /// Returns true when the reaction was newly counted, false when this member
  /// had already given the same reaction.
  Future<bool> react({
    required String roomId,
    required String messageId,
    required String type,
  }) async {
    final result = await _functions.httpsCallable('reactToMessage').call(
      <String, dynamic>{'roomId': roomId, 'messageId': messageId, 'type': type},
    );
    final data = result.data;
    return !(data is Map && data['already'] == true);
  }

  Future<void> requestHitlPing({
    required String reason,
    required String snippet,
  }) async {
    await _functions.httpsCallable('requestContributorHitl').call({
      'reason': reason,
      'snippet': snippet,
    });
  }
}

/// Compress chat image bytes toward &lt;150KB using Flutter image_picker quality
/// knobs at pick time — helper documents the target for callers.
int chatImageQualityForBytes(int? estimatedBytes) {
  if (estimatedBytes == null) return 70;
  if (estimatedBytes > 800000) return 45;
  if (estimatedBytes > 400000) return 55;
  if (estimatedBytes > 200000) return 65;
  return 75;
}

/// Merge/replace one message into a room page by id (cache + live tail).
///
/// Why: optimistic `local-ai-*` bubbles must yield to the server twin so the
/// guide reply does not vanish (or double) after `ragChat` publishes.
List<RoomMessage> mergeMessagesById(
  List<RoomMessage> existing,
  RoomMessage message,
) {
  final byId = {for (final m in existing) m.id: m};
  List<Map<String, String>> carriedCitations = const [];
  if (message.fromAi && !message.isLocalOptimistic) {
    final incomingText = message.text.trim();
    byId.removeWhere((id, m) {
      if (!m.isLocalOptimistic || !m.fromAi) return false;
      final matchClient =
          message.clientId.isNotEmpty && m.clientId == message.clientId;
      final matchText =
          incomingText.isNotEmpty && m.text.trim() == incomingText;
      if (!matchClient && !matchText) return false;
      if (carriedCitations.isEmpty && m.citations.isNotEmpty) {
        carriedCitations = m.citations;
      }
      return true;
    });
  }
  final prior = byId[message.id];
  // Keep richer citations if optimistic/local or prior had them and the
  // incoming snapshot is thin.
  final richCites = message.citations.isNotEmpty
      ? message.citations
      : (prior != null && prior.citations.isNotEmpty
            ? prior.citations
            : carriedCitations);
  final merged =
      richCites != message.citations ||
          (prior != null && message.clientId.isEmpty)
      ? RoomMessage(
          id: message.id,
          authorId: message.authorId,
          text: message.text,
          createdAt: message.createdAt,
          status: message.status,
          clientId: message.clientId.isNotEmpty
              ? message.clientId
              : (prior?.clientId ?? ''),
          nametag: message.nametag ?? prior?.nametag,
          nametagVerified: message.nametagVerified,
          fromAi: message.fromAi,
          isSystem: message.isSystem,
          fromStaff: message.fromStaff || (prior?.fromStaff ?? false),
          helpfulCount: message.helpfulCount,
          verifiedCount: message.verifiedCount,
          aiNote: message.aiNote ?? prior?.aiNote,
          priority: message.priority,
          citations: richCites,
          appActions: message.appActions.isNotEmpty
              ? message.appActions
              : (prior?.appActions ?? const []),
          replyTo: message.replyTo ?? prior?.replyTo,
          cautionAcknowledged:
              message.cautionAcknowledged ||
              (prior?.cautionAcknowledged ?? false),
          cautionKind: message.cautionKind ?? prior?.cautionKind,
          messageKind: message.messageKind ?? prior?.messageKind,
          contentId: message.contentId ?? prior?.contentId,
          threadRootId: message.threadRootId ?? prior?.threadRootId,
          replyCount: message.replyCount > 0
              ? message.replyCount
              : (prior?.replyCount ?? 0),
          media: message.media.isNotEmpty
              ? message.media
              : (prior?.media ?? const []),
        )
      : message;
  byId[merged.id] = merged;
  return byId.values.toList();
}

/// Scroll position (0–1 of the max extent) that puts the item at [index] in
/// view before it is built. ListView.builder only builds visible items, so a
/// far-away reply cannot be found by key until a jump brings it on screen.
double scrollFractionForIndex(int index, int count) {
  if (count <= 1) return 0;
  return (index / (count - 1)).clamp(0.0, 1.0).toDouble();
}

/// Stable shuffle for priority bump (Silver questions float slightly).
List<RoomMessage> sortRoomMessages(List<RoomMessage> input) {
  final list = List<RoomMessage>.from(input);
  list.sort((a, b) {
    // Chronological ascending for chat UI
    final byTime = a.createdAt.compareTo(b.createdAt);
    if (byTime != 0) return byTime;
    return a.id.compareTo(b.id);
  });
  return list;
}

/// Tiny deterministic jitter helper (tests / future ranking).
double priorityJitter(String id) {
  var h = 0;
  for (final c in id.codeUnits) {
    h = (h * 31 + c) & 0xffff;
  }
  return (h % 1000) / 1000.0;
}

final _rng = Random();
int debugRandomSeed() => _rng.nextInt(1 << 20);
