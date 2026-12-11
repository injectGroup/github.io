import 'package:gudgide/widgets/validated_text_field.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/chat/ai_reply_report_sheet.dart';
import 'package:gudgide/features/chat/chat_message_media.dart';
import 'package:gudgide/features/chat/chat_scroll_anchor.dart';
import 'package:gudgide/features/chat/community_rules.dart';
import 'package:gudgide/features/chat/chat_topic_taxonomy.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/features/chat/member_report_sheet.dart';
import 'package:gudgide/features/chat/message_caution_sheet.dart';
import 'package:gudgide/features/chat/chat_thread_sheet.dart';
import 'package:gudgide/features/chat/tag_search_sheet.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/features/workspace/workspace_action_card.dart';
import 'package:gudgide/services/ai_usage_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/chat_unread_service.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/composer_draft_store.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/moderation_client.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/strike_policy.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/ai_message_format.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/ai_resource_steps.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/top_notice.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.session,
    this.tabActive = true,
  });

  final SessionState session;

  /// Why: IndexedStack keeps Chat mounted — only clear unread when this tab
  /// is actually showing.
  final bool tabActive;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final controller = TextEditingController();
  final rag = RagClient();
  final chat = CommunityChatService();
  final ChatUnreadService _chatUnread = ChatUnreadService();
  final ModerationClient moderation = CallableModerationClient();
  final scrollController = ScrollController();
  final composerFocus = FocusNode();

  /// Stable unread stream so ListView rebuilds do not re-baseline watermarks.
  Stream<Map<String, int>>? _unreadByRoomStream;
  Corridor? _unreadByRoomCorridor;
  bool? _unreadByRoomPlus;

  /// The `@name` / `#topic` word under the cursor; drives the suggestion strip.
  ComposerToken? _composerToken;

  bool lookingDown = false;
  bool guideThinking = false;
  bool loadingRoom = false;

  /// Live tail advanced while the member is scrolled up on the Chat tab.
  bool _newMessagesBelow = false;

  /// Foreign messages landed while Chat was off-screen — do not auto-clear
  /// unread until the member is back on Chat and at the newest messages.
  bool _arrivedUnreadWhileAway = false;
  String? roomId;

  /// Why: soft-default home room only until the member picks another this session.
  bool _userPickedRoom = false;
  bool _bootstrapping = false;

  /// Why: after a community-room attempt without government ID, keep the
  /// composer on the setup assistant until they finish or dismiss into
  /// normal Private AI.
  bool _communityIdAssist = false;

  /// Why: Stage / profile gate banners used to omit Close; members tapped the
  /// leading error icon expecting dismiss. Track which notice key was closed
  /// so a room switch (or new gate) can show again.
  String? _dismissedStateNoticeKey;

  late Corridor _activeCorridor;
  List<RoomMessage> roomMessages = [];

  /// Message the next send answers directly; cleared on send or room change.
  RoomMessage? _replyingTo;

  /// Message opened from a reply alert; highlighted briefly, then cleared.
  String? _highlightedMessageId;
  Timer? _highlightTimer;

  /// One key per rendered message so a focus request can scroll to it.
  final Map<String, GlobalKey> _messageKeys = {};
  StreamSubscription<List<RoomMessage>>? _liveSub;
  List<WorkspaceAiAction> _workspaceActions = const [];

  final _memberReports = MemberReportService();
  final _publicProfiles = PublicProfileService();
  StreamSubscription<Set<String>>? _blockedSub;
  Set<String> _blockedAuthorIds = const {};

  /// Live AI allowance (`users/{uid}/usage/ai`) for composer notices.
  StreamSubscription<Map<String, dynamic>?>? _aiUsageSub;
  Map<String, dynamic>? _aiUsage;

  /// Why: near-exhausted can be dismissed once; exhausted stays until allowance
  /// changes (Plus purchase / month roll).
  String? _dismissedAiUsageNoticeKey;

  /// Live `publicProfiles` photo URLs by author — prefer over send-time nametag.
  final Map<String, String> _liveAuthorPhotos = {};
  int _authorPhotoSyncEpoch = 0;

  /// Messages this member reported or blocked, hidden for them at once.
  final Set<String> _hiddenByReport = {};

  /// Debounces saving the reading position while the member scrolls.
  Timer? _anchorTimer;

  /// Debounces unfinished composer text so app exit does not lose it.
  Timer? _composerDraftTimer;

  /// Why: room switches clear then restore; ignore saves until restore finishes.
  bool _composerDraftReady = false;

  /// False while a room loads and its saved position is being restored, so the
  /// jumps made by the restore are never saved as the member's position.
  bool _positionRestored = false;

  /// Bumped whenever something else takes over the scroll position (a new
  /// room load, a reply alert), so an in-flight restore stops instead of
  /// jumping over it.
  int _restoreEpoch = 0;

  /// Set once an older-page load returns nothing new, to stop re-querying.
  bool _reachedRoomStart = false;

  /// Reactions this member gave this session, keyed `messageId:type`.
  ///
  /// Why: the live tail only streams messages newer than the last one loaded,
  /// so counts on older messages never refresh, and the callable adds a round
  /// trip. The value is the server count seen at tap time: while the server
  /// count has not passed it, the UI shows one more so the tap counts at once.
  /// -1 means the server already had this reaction, so nothing is added.
  final Map<String, int> _givenReactions = {};

  /// Expand-under-composer panels (never a second stacked modal).
  ComposerTrigger? _tagBrowse;
  MessageCaution? _pendingCaution;
  String? _pendingCautionDraft;
  String? _cautionBypassDraft;
  RoomMessage? _inlineReportMessage;
  String? _inlineAiReportText;

  /// Pending Tier-1 image attach (cleared on send / remove).
  ChatMediaItem? _pendingMedia;
  var _attachBusy = false;

  GuideCompanion get _headerCompanion {
    for (final m in widget.session.communityMessages.reversed) {
      if (m.fromAi && m.companion != null) return m.companion!;
    }
    // Why: persona follows message topic (CompanionRouter), not a Settings pin.
    return GuideCompanion.general;
  }

  /// Account-ready unlocks Private AI rooms; community still needs ID 100.
  bool get _useRooms =>
      widget.session.canUsePrivateAi &&
      FirebaseAuth.instance.currentUser != null;

  String get _composerDraftKey {
    if (_inPrivateAiChat) return ComposerDraftStore.keyAiChat();
    final id = roomId;
    if (_useRooms && id != null) return ComposerDraftStore.keyChatRoom(id);
    return ComposerDraftStore.keyAiChat();
  }

  /// Lounge Private AI — Firestore `pai_{uid}` (owner + staff).
  bool get _inPrivateAiChat => isPrivateAiRoomId(roomId);

  void _clearExpandPanels() {
    _tagBrowse = null;
    _pendingCaution = null;
    _pendingCautionDraft = null;
    _inlineReportMessage = null;
    _inlineAiReportText = null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activeCorridor = widget.session.corridor;
    widget.session.addListener(_onSessionChanged);
    _aiUsageSub = AiUsageService().watchUsage().listen((usage) {
      if (!mounted) return;
      setState(() => _aiUsage = usage);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeNudgeToProfile();
      _bootstrapRoom();
      unawaited(_restoreComposerDraft());
    });
    scrollController.addListener(_onScroll);
    controller.addListener(_onComposerChanged);
    ChatFocus.pending.addListener(_onChatFocusRequested);
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.tabActive && widget.tabActive) {
      // Why: activity that arrived off-tab must stay unread until the member
      // actually views the newest messages (scroll / jump), not merely opens Chat.
      if (_arrivedUnreadWhileAway) {
        if (_isAtNewest()) {
          _maybeMarkCurrentRoomRead();
        } else if (mounted) {
          setState(() => _newMessagesBelow = true);
        }
      } else {
        _maybeMarkCurrentRoomRead();
      }
    }
  }

  bool _isAtNewest() {
    // Why: without a live viewport we cannot claim the member has seen the
    // newest messages (IndexedStack off-tab / mid-rebuild).
    if (!scrollController.hasClients) return false;
    final position = scrollController.position;
    return position.pixels >= position.maxScrollExtent - 48;
  }

  void _maybeMarkCurrentRoomRead() {
    final id = roomId;
    if (!widget.tabActive || id == null || !_useRooms || _inPrivateAiChat) {
      return;
    }
    // Why: Free locked community tiles keep unread until Plus opens them.
    final current = _currentRoom;
    if (current != null &&
        !canOpenCommunityTranscript(
          room: current,
          isPlus: _canAccessJourneyChat,
        )) {
      return;
    }
    if (!_positionRestored || loadingRoom) return;
    if (!_isAtNewest()) return;
    if (_newMessagesBelow && mounted) {
      setState(() => _newMessagesBelow = false);
    } else {
      _newMessagesBelow = false;
    }
    _arrivedUnreadWhileAway = false;
    unawaited(_chatUnread.markRoomRead(id));
  }

  void _playMessageSoundIfNeeded() {
    if (!widget.session.profile.notificationsEnabled) return;
    unawaited(
      NotificationSoundService().playMessage(
        soundId: widget.session.profile.messageNotificationSoundId,
        notificationsEnabled: true,
      ),
    );
  }

  /// Why: `watchUnreadByRoom` opens Firestore listeners + may baseline; a new
  /// stream on every build would cancel/relisten and race-clear badges.
  Stream<Map<String, int>> _watchUnreadByRoom({
    required Corridor corridor,
    required bool isPlus,
  }) {
    if (_unreadByRoomStream != null &&
        _unreadByRoomCorridor == corridor &&
        _unreadByRoomPlus == isPlus) {
      return _unreadByRoomStream!;
    }
    _unreadByRoomCorridor = corridor;
    _unreadByRoomPlus = isPlus;
    _unreadByRoomStream = _chatUnread.watchUnreadByRoom(
      corridor: corridor,
      isPlus: isPlus,
    );
    return _unreadByRoomStream!;
  }

  Future<void> _refreshCurrentRoom() async {
    final id = roomId;
    if (id == null) return;
    PublicProfileService.invalidate();
    _liveAuthorPhotos.clear();
    await _switchRoom(id, userInitiated: false);
    if (mounted) unawaited(_syncLiveAuthorPhotos());
  }

  /// Prefers current `publicProfiles/{uid}.photoUrl` over stale message nametags.
  Future<void> _syncLiveAuthorPhotos() async {
    final authors = <String>{};
    for (final m in roomMessages) {
      if (m.fromAi || m.isSystem) continue;
      final id = m.authorId.trim();
      if (id.isEmpty) continue;
      authors.add(id);
    }
    final missing =
        authors.where((id) => !_liveAuthorPhotos.containsKey(id)).toList();
    if (missing.isEmpty) return;
    final epoch = ++_authorPhotoSyncEpoch;
    var changed = false;
    for (final id in missing) {
      final card = await _publicProfiles.fetch(id);
      if (!mounted || epoch != _authorPhotoSyncEpoch) return;
      final url = ProfilePhotoAvatar.httpUrl(card?.photoUrl ?? '') ?? '';
      _liveAuthorPhotos[id] = url;
      changed = true;
    }
    if (changed && mounted) setState(() {});
  }

  void _jumpToNewMessages() {
    setState(() {
      _newMessagesBelow = false;
      _arrivedUnreadWhileAway = false;
    });
    _scrollToBottom();
    _maybeMarkCurrentRoomRead();
  }

  @override
  void dispose() {
    final draftSnap = controller.text;
    final draftKey = _composerDraftKey;
    final ready = _composerDraftReady;
    _composerDraftTimer?.cancel();
    if (ready) {
      unawaited(ComposerDraftStore.save(draftKey, draftSnap));
    }
    WidgetsBinding.instance.removeObserver(this);
    widget.session.removeListener(_onSessionChanged);
    scrollController.removeListener(_onScroll);
    ChatFocus.pending.removeListener(_onChatFocusRequested);
    _highlightTimer?.cancel();
    _anchorTimer?.cancel();
    _liveSub?.cancel();
    _blockedSub?.cancel();
    _aiUsageSub?.cancel();
    controller.dispose();
    composerFocus.dispose();
    scrollController.dispose();
    super.dispose();
  }

  /// Metering tier for display: staff / Plus-for-all count as Plus.
  PlanTier get _aiMeterTier =>
      isPlusMember(widget.session.profile, roles: widget.session.roles)
          ? PlanTier.plus
          : PlanTier.free;

  String _aiUsageNoticeKey(AiAllowanceNoticeLevel level, int left) =>
      '${level.name}-$left';

  /// Soft heads-up only when nearly exhausted — out of credits is a normal
  /// guide chat bubble (not a notification banner).
  Widget? _aiUsageComposerBanner() {
    final now = DateTime.now();
    final tier = _aiMeterTier;
    final level = AiAllowance.noticeLevel(tier, _aiUsage, now: now);
    if (level != AiAllowanceNoticeLevel.nearExhausted) return null;
    final left = AiAllowance.creditsLeft(tier, _aiUsage, now: now);
    final key = _aiUsageNoticeKey(level, left);
    if (_dismissedAiUsageNoticeKey == key) return null;
    final message = AiAllowance.noticeMessage(tier, _aiUsage, now: now);
    if (message == null || message.isEmpty) return null;
    // Why: banner copy may include `[Plan](app:…)` markup — show plain label.
    final plain = aiMessagePlainText(message);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: InlineNoticeBanner(
        notice: InlineNotice(
          id: 'chat-ai-usage-$key',
          slotId: 'chat-ai-usage',
          kind: InlineNoticeKind.info,
          message: plain,
          createdAt: DateTime.now(),
        ),
        onClose: () => setState(() => _dismissedAiUsageNoticeKey = key),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_flushComposerDraft());
    }
  }

  Future<void> _restoreComposerDraft() async {
    _composerDraftReady = false;
    _composerDraftTimer?.cancel();
    final draft = await ComposerDraftStore.load(_composerDraftKey);
    if (!mounted) return;
    if (draft.isNotEmpty && controller.text.isEmpty) {
      controller.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
      setState(() => lookingDown = true);
    }
    _composerDraftReady = true;
  }

  Future<void> _flushComposerDraft() async {
    _composerDraftTimer?.cancel();
    if (!_composerDraftReady) return;
    await ComposerDraftStore.save(_composerDraftKey, controller.text);
  }

  void _clearComposerDraft() {
    _composerDraftTimer?.cancel();
    unawaited(ComposerDraftStore.clear(_composerDraftKey));
  }

  void _onSessionChanged() {
    if (!mounted || _bootstrapping) return;
    final next = widget.session.corridor;
    if (next != _activeCorridor) {
      // Why: Settings NG↔UK flips room ids; drop in-session pick and re-home.
      _activeCorridor = next;
      _userPickedRoom = false;
      if (_useRooms) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _bootstrapRoom();
        });
      }
      return;
    }
    if (_userPickedRoom) return;
    // Why: identity-100 unlocks rooms after Profile registration; Journey pin
    // may also land after the first failed bootstrap — soft-default again.
    if (!_useRooms) return;
    final home = chat.defaultRoomIdFor(
      widget.session.corridor,
      stageNumber: _userStageNumber,
      isPlus: _canAccessJourneyChat,
    );
    if (roomId != null && roomId == home) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _userPickedRoom || _bootstrapping) return;
      if (!_useRooms) return;
      _bootstrapRoom();
    });
  }

  void _onComposerChanged() {
    final selection = controller.selection;
    final cursor = selection.isValid
        ? selection.baseOffset
        : controller.text.length;
    final next = activeComposerToken(controller.text, cursor);
    if (next != _composerToken && mounted) {
      setState(() => _composerToken = next);
    }
    if (!_composerDraftReady) return;
    _composerDraftTimer?.cancel();
    _composerDraftTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || !_composerDraftReady) return;
      unawaited(ComposerDraftStore.save(_composerDraftKey, controller.text));
    });
  }

  void _applySuggestion(ComposerToken token, String value) {
    final applied = applyComposerSuggestion(controller.text, token, value);
    controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
    );
    composerFocus.requestFocus();
  }

  void _openTagSearch(ComposerTrigger trigger) {
    setState(() {
      _tagBrowse = _tagBrowse == trigger ? null : trigger;
      _pendingCaution = null;
      _pendingCautionDraft = null;
      _inlineReportMessage = null;
      _inlineAiReportText = null;
    });
  }

  void _applyTagPick(ComposerTrigger trigger, String picked) {
    final selection = controller.selection;
    final cursor = selection.isValid
        ? selection.baseOffset
        : controller.text.length;
    final applied = insertComposerTag(controller.text, cursor, trigger, picked);
    controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
    );
    setState(() => _tagBrowse = null);
    composerFocus.requestFocus();
  }

  /// Starts a direct reply and addresses the author with `@name`.
  void _startReply(RoomMessage m) {
    setState(() => _replyingTo = m);
    final name = m.nametag?.displayName.trim() ?? '';
    if (name.isNotEmpty) {
      final mention = '@${mentionHandle(name)} ';
      if (!controller.text.startsWith(mention)) {
        final text = '$mention${controller.text}';
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
    composerFocus.requestFocus();
  }

  void _onScroll() {
    if (!scrollController.hasClients || roomId == null) return;
    // Why: restore jumps and room loads are not the member's own scrolling.
    if (!_positionRestored || loadingRoom) return;
    _anchorTimer?.cancel();
    _anchorTimer = Timer(
      const Duration(milliseconds: 400),
      _saveReadingPosition,
    );
    // Why: older history sits above, so it loads when the member nears the top.
    if (scrollController.position.pixels <= 80 && !_reachedRoomStart) {
      _loadOlder();
    }
  }

  /// Id of the top-most message fully on screen, or null when none is built.
  String? _topVisibleMessageId() {
    final pixels = scrollController.position.pixels;
    for (final m in _visibleRoomMessages()) {
      final box = _messageKeys[m.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) continue;
      final top = viewport.getOffsetToReveal(box, 0).offset;
      if (top >= pixels - 1) return m.id;
    }
    return null;
  }

  /// Saves where the member is: the top message on screen, or nothing when
  /// they are at the newest messages.
  void _saveReadingPosition() {
    final room = roomId;
    if (room == null || !_positionRestored || !scrollController.hasClients) {
      return;
    }
    final position = scrollController.position;
    final atNewest = position.pixels >= position.maxScrollExtent - 48;
    unawaited(
      ChatScrollAnchor.save(room, atNewest ? null : _topVisibleMessageId()),
    );
    // Why: scroll-extent changes while IndexedStack keeps Chat mounted must
    // not clear badges when the member is on another shell tab.
    if (atNewest && widget.tabActive) {
      _maybeMarkCurrentRoomRead();
    }
  }

  /// Puts the list back where the member left [room], or at the newest
  /// messages when there is nothing usable saved.
  Future<void> _restoreReadingPosition(String room, int epoch) async {
    final saved = await ChatScrollAnchor.load(room);
    if (!mounted || roomId != room || epoch != _restoreEpoch) return;
    final anchor = restorableAnchor(saved, roomMessages.map((m) => m.id));
    void done() {
      if (mounted && roomId == room && epoch == _restoreEpoch) {
        _positionRestored = true;
      }
    }

    if (anchor == null) {
      _jumpToNewest(epoch: epoch, onDone: done);
    } else {
      _scrollToMessage(
        anchor,
        alignment: 0,
        animate: false,
        epoch: epoch,
        onDone: done,
      );
    }
  }

  /// Jumps to the bottom for a few frames: the list builds lazily, so its
  /// extent grows as real item heights replace estimates.
  void _jumpToNewest({int attempt = 0, int? epoch, VoidCallback? onDone}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || (epoch != null && epoch != _restoreEpoch)) return;
      if (!scrollController.hasClients) {
        onDone?.call();
        return;
      }
      scrollController.jumpTo(scrollController.position.maxScrollExtent);
      if (attempt >= 3) {
        onDone?.call();
        return;
      }
      _jumpToNewest(attempt: attempt + 1, epoch: epoch, onDone: onDone);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  int get _userStageNumber => effectiveJourneyStageNumber(widget.session);

  List<String> get _topicTags =>
      rankedTopicTags(_userStageNumber, corridor: widget.session.corridor);

  /// Journey room picker / reads: Plus or staff (mirrors firestore.rules).
  bool get _canAccessJourneyChat => canAccessJourneyChatRooms(
        widget.session.profile,
        roles: widget.session.roles,
      );

  ChatRoomInfo? get _currentRoom => roomId == null
      ? null
      : chatRoomById(
          roomId!,
          corridor: corridorCode(widget.session.corridor),
        );

  bool get _canWriteCurrentRoom {
    if (_inPrivateAiChat) return true;
    final room = _currentRoom;
    if (room == null) return false;
    return canWriteToRoom(
      userStage: _userStageNumber,
      room: room,
      isPlus: _canAccessJourneyChat,
    );
  }

  /// Why: blocked members come from the member's own user doc, so a block made
  /// on another device also hides that member here.
  void _watchBlockedMembers(String uid) {
    _blockedSub ??= _memberReports
        .watchBlockedIds(uid)
        .listen(
          (ids) {
            if (mounted) setState(() => _blockedAuthorIds = ids);
          },
          onError: (Object e) {
            debugPrint('member_blocks_watch_failed: ${e.runtimeType}');
          },
        );
  }

  Future<void> _bootstrapRoom() async {
    if (!_useRooms || _bootstrapping) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) _watchBlockedMembers(uid);
    _bootstrapping = true;
    setState(() => loadingRoom = true);
    try {
      await chat.ensureRooms();
      final home = chat.defaultRoomIdFor(
        widget.session.corridor,
        stageNumber: _userStageNumber,
        isPlus: _canAccessJourneyChat,
      );
      final id = _userPickedRoom && isPrivateAiRoomId(roomId)
          ? (roomId == kPrivateAiChatId
              ? privateAiRoomIdFor(uid ?? '')
              : roomId!)
          : _userPickedRoom
          ? chat.resolveRoomId(
              roomId,
              corridor: widget.session.corridor,
              stageNumber: _userStageNumber,
              isPlus: _canAccessJourneyChat,
            )
          : home;
      if (isPrivateAiRoomId(id) && (uid == null || uid.isEmpty)) {
        setState(() => loadingRoom = false);
        return;
      }
      await _switchRoom(
        id == kPrivateAiChatId && uid != null
            ? privateAiRoomIdFor(uid)
            : id,
        userInitiated: false,
      );
    } catch (e) {
      // Why: raw `[cloud_firestore/…]` reads as "Cloudflare" in TestFlight;
      // recover identity lag / Free→Journey denials before any snackbar.
      final recovered = await _recoverBootstrapFailure(e);
      if (!recovered && mounted) {
        _showChatOpenFailure(e);
      }
    } finally {
      _bootstrapping = false;
      if (mounted) setState(() => loadingRoom = false);
      // Why: a reply alert may have asked for a room while bootstrap was running.
      unawaited(_consumeChatFocus());
    }
  }

  /// Firestore / callable code from FlutterFire exceptions (never dump HTML).
  String? _firebaseErrorCode(Object e) {
    if (e is FirebaseException) return e.code;
    if (e is FirebaseFunctionsException) return e.code;
    final text = e.toString();
    if (text.contains('permission-denied')) return 'permission-denied';
    if (text.contains('unauthenticated')) return 'unauthenticated';
    if (text.contains('unavailable')) return 'unavailable';
    if (text.contains('deadline-exceeded')) return 'deadline-exceeded';
    return null;
  }

  /// Short copy for Chat open failures — no raw `cloud_firestore` strings.
  String _chatOpenErrorMessage(Object e) {
    final code = _firebaseErrorCode(e);
    if (code == 'permission-denied' || code == 'unauthenticated') {
      if (!widget.session.canJoinCommunityChat) {
        return ProfileGateNotices.messageFor(
          session: widget.session,
          reason: ProfileGateReason.joinCommunity,
        );
      }
      if (!_canAccessJourneyChat) {
        return 'Open Private AI (free). Community rooms need gudgide Plus.';
      }
      return 'Chat could not open. Switch rooms, then try again.';
    }
    if (code == 'unavailable' || code == 'deadline-exceeded') {
      return 'Chat is offline right now. Check your connection. '
          'Send another message to try again.';
    }
    return 'Chat room unavailable. Send another message to try again.';
  }

  String _privateAiOpenErrorMessage(Object e) {
    final code = _firebaseErrorCode(e);
    if (code == 'permission-denied' || code == 'unauthenticated') {
      if (!widget.session.canUsePrivateAi) {
        return ProfileGateNotices.messageFor(
          session: widget.session,
          reason: ProfileGateReason.openPrivateAi,
        );
      }
      return 'Private AI could not open. Save Profile once, then try again.';
    }
    if (code == 'unavailable' || code == 'deadline-exceeded') {
      return 'Private AI is offline right now. Check your connection. '
          'Send another message to try again.';
    }
    return 'Private AI unavailable. Send another message to try again.';
  }

  /// Identity gates use the shared error TopNotice; other failures stay plain.
  void _showChatOpenFailure(Object e) {
    final code = _firebaseErrorCode(e);
    final identityDenied = (code == 'permission-denied' ||
            code == 'unauthenticated') &&
        !widget.session.canJoinCommunityChat;
    if (identityDenied) {
      ProfileGateNotices.show(
        context,
        session: widget.session,
        reason: ProfileGateReason.joinCommunity,
      );
      return;
    }
    TopNoticeMessenger.of(context).showSnackBar(
      inlineNoticeSnackBar(
        context,
        message: _chatOpenErrorMessage(e),
        kind: InlineNoticeKind.error,
      ),
    );
  }

  void _showPrivateAiOpenFailure(Object e) {
    final code = _firebaseErrorCode(e);
    final identityDenied = (code == 'permission-denied' ||
            code == 'unauthenticated') &&
        !widget.session.canUsePrivateAi;
    if (identityDenied) {
      ProfileGateNotices.show(
        context,
        session: widget.session,
        reason: ProfileGateReason.openPrivateAi,
      );
      return;
    }
    TopNoticeMessenger.of(context).showSnackBar(
      inlineNoticeSnackBar(
        context,
        message: _privateAiOpenErrorMessage(e),
        kind: InlineNoticeKind.error,
      ),
    );
  }

  /// Soft-recover common App Store / TestFlight denials before surfacing copy.
  Future<bool> _recoverBootstrapFailure(Object e) async {
    if (!mounted) return false;
    final code = _firebaseErrorCode(e);
    if (code != 'permission-denied') return false;

    // Why: Free soft-defaults to Private AI; stale Journey/Lounge picks must
    // not keep retrying community rooms they cannot open.
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final fallback = (uid == null || uid.isEmpty)
        ? kPrivateAiChatId
        : privateAiRoomIdFor(uid);
    if (roomId != fallback) {
      try {
        await _switchRoom(fallback, userInitiated: false);
        return true;
      } catch (_) {
        // Fall through to lean identity sync / snackbar.
      }
    }

    // Why: local identity can hit account-ready before users/{uid}.identityLevel
    // is written. Lean write only — full persistProfile can fail on locked fields.
    if (widget.session.canUsePrivateAi) {
      try {
        await AuthService().persistIdentityLevelForChat(widget.session);
        await chat.ensureRooms();
        await _switchRoom(fallback, userInitiated: false);
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  void _onChatFocusRequested() => unawaited(_consumeChatFocus());

  /// Opens the room of a reply / unread alert, loads the reply if it is
  /// outside the newest page, then scrolls to it and highlights it.
  Future<void> _consumeChatFocus() async {
    final target = ChatFocus.pending.value;
    if (target == null || !mounted) return;
    // Why: leave pending until bootstrap / room page is ready — clearing early
    // dropped reply deep links that arrived mid-load.
    if (_bootstrapping || loadingRoom) return;
    if (!_useRooms) {
      ChatFocus.pending.value = null;
      // Why: reply / OS alerts used to clear with no prompt — members missed it.
      ProfileGateNotices.show(
        context,
        session: widget.session,
        reason: ProfileGateReason.openCommunication,
      );
      return;
    }

    final focusRoomId = target.roomId.trim();
    final messageId = target.messageId?.trim();
    // Why: `_enterPrivateAiChat` always opens the signed-in user's PAI. Staff
    // deep links to another member's `pai_*` must go to Admin profile chat.
    final paiOwner = privateAiOwnerUid(focusRoomId);
    final selfUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    if (paiOwner != null &&
        selfUid.isNotEmpty &&
        paiOwner != selfUid &&
        widget.session.isAdmin) {
      ChatFocus.pending.value = null;
      if (!mounted) return;
      await openAppNavTarget(
        context,
        'admin.customer.$paiOwner.privateAi',
      );
      return;
    }

    final targetRoom = chatRoomById(
      focusRoomId,
      corridor: corridorCode(widget.session.corridor),
    );
    // Why: Free community opens show the Plus notice (no transcript jump).
    if (targetRoom == null ||
        !canOpenCommunityTranscript(
          room: targetRoom,
          isPlus: _canAccessJourneyChat,
        )) {
      ChatFocus.pending.value = null;
      if (roomId != focusRoomId) {
        await _switchRoom(focusRoomId);
      }
      return;
    }

    ChatFocus.pending.value = null;

    if (roomId != focusRoomId) {
      await _switchRoom(focusRoomId);
      if (!mounted) return;
    }

    // Why: OS "new chat activity" banners carry the unread room but not a
    // message id — switching rooms is the exact destination in that case.
    if (messageId == null || messageId.isEmpty) {
      return;
    }

    // Why: the alert's message wins over the saved reading position.
    final focusEpoch = ++_restoreEpoch;
    _positionRestored = true;
    if (roomId != focusRoomId) {
      _showReplyUnavailable();
      return;
    }

    if (!roomMessages.any((m) => m.id == messageId)) {
      final fetched = await chat.loadMessage(focusRoomId, messageId);
      if (!mounted || focusEpoch != _restoreEpoch) return;
      if (fetched == null) {
        _showReplyUnavailable();
        return;
      }
      setState(() {
        roomMessages = sortRoomMessages(
          mergeMessagesById(roomMessages, fetched),
        );
      });
    }

    if (!mounted || focusEpoch != _restoreEpoch) return;
    setState(() => _highlightedMessageId = messageId);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _highlightedMessageId = null);
    });
    _scrollToMessage(messageId, epoch: focusEpoch);
  }

  void _showReplyUnavailable() {
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('That reply is no longer available.')),
    );
  }

  /// Jumps near the message, then ensures it is visible once it is built.
  /// Retries a few frames because the list builds items lazily.
  ///
  /// [onDone] runs once the message is placed, or when it cannot be found.
  void _scrollToMessage(
    String messageId, {
    int attempt = 0,
    double alignment = 0.5,
    bool animate = true,
    int? epoch,
    VoidCallback? onDone,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || (epoch != null && epoch != _restoreEpoch)) return;
      if (!scrollController.hasClients) {
        onDone?.call();
        return;
      }
      final builtContext = _messageKeys[messageId]?.currentContext;
      if (builtContext != null) {
        unawaited(
          Scrollable.ensureVisible(
            builtContext,
            alignment: alignment,
            duration: !animate || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
          ).whenComplete(() => onDone?.call()),
        );
        return;
      }
      final visible = _visibleRoomMessages();
      final index = visible.indexWhere((m) => m.id == messageId);
      if (attempt >= 5 || index < 0) {
        onDone?.call();
        return;
      }
      scrollController.jumpTo(
        scrollController.position.maxScrollExtent *
            scrollFractionForIndex(index, visible.length),
      );
      _scrollToMessage(
        messageId,
        attempt: attempt + 1,
        alignment: alignment,
        animate: animate,
        epoch: epoch,
        onDone: onDone,
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _switchRoom(String id, {bool userInitiated = true}) async {
    if (isPrivateAiRoomId(id)) {
      if (userInitiated) {
        setState(() => _communityIdAssist = false);
      }
      await _enterPrivateAiChat(userInitiated: userInitiated);
      return;
    }
    if (!widget.session.canJoinCommunityChat) {
      await _beginCommunityIdentityAssist(userInitiated: userInitiated);
      return;
    }
    setState(() => _communityIdAssist = false);
    final resolved = chat.resolveRoomId(
      id,
      corridor: widget.session.corridor,
      stageNumber: _userStageNumber,
      isPlus: _canAccessJourneyChat,
    );
    await _liveSub?.cancel();
    // Why: remember where they stopped in the room being left before it is
    // replaced, then hold saves until the new room's position is restored.
    _anchorTimer?.cancel();
    _saveReadingPosition();
    // Why: SharedPreferences must not block the first paint of the next room.
    unawaited(_flushComposerDraft());
    _composerDraftReady = false;
    _composerDraftTimer?.cancel();
    final epoch = ++_restoreEpoch;
    final cached = chat.cachedPage(resolved) ?? const <RoomMessage>[];
    final cacheWarm = cached.isNotEmpty;
    setState(() {
      _positionRestored = false;
      _reachedRoomStart = false;
      if (userInitiated) _userPickedRoom = true;
      roomId = resolved;
      // Why: a reply target belongs to the room it was picked in.
      _replyingTo = null;
      roomMessages = List<RoomMessage>.from(cached);
      loadingRoom = !cacheWarm;
      _newMessagesBelow = false;
      // Why: do not carry an unfinished draft from the previous room.
      controller.clear();
      lookingDown = false;
      _clearExpandPanels();
      _cautionBypassDraft = null;
    });
    unawaited(_restoreComposerDraft());
    // Why: Free sees Lounge + Journey tiles for unread, but transcripts need Plus.
    final resolvedRoom = chatRoomById(
      resolved,
      corridor: corridorCode(widget.session.corridor),
    );
    if (resolvedRoom == null ||
        !canOpenCommunityTranscript(
          room: resolvedRoom,
          isPlus: _canAccessJourneyChat,
        )) {
      setState(() {
        roomMessages = [];
        loadingRoom = false;
      });
      return;
    }
    final pendingLocal = roomMessages
        .where((m) => m.isLocalOptimistic)
        .toList();
    List<RoomMessage> page;
    if (cacheWarm) {
      // Stale-while-revalidate: paint cache, attach live tail, refresh in bg.
      page = cached;
      unawaited(_refreshRoomPageInBackground(resolved, epoch));
    } else {
      page = await chat.loadRecent(resolved);
      if (!mounted || epoch != _restoreEpoch) return;
    }
    // Newest-first from query → chronological for UI
    var chrono = sortRoomMessages(page);
    // Why: keep optimistic AI bubbles until the published twin lands.
    for (final local in pendingLocal) {
      chrono = sortRoomMessages(mergeMessagesById(chrono, local));
    }
    final newest = chrono.isEmpty ? DateTime.now() : chrono.last.createdAt;
    setState(() {
      roomMessages = chrono;
      loadingRoom = false;
    });
    unawaited(_syncLiveAuthorPhotos());
    // Why: wait one frame so the list exists before it is scrolled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_restoreReadingPosition(resolved, epoch));
    });
    WidgetsBinding.instance.scheduleFrame();
    _liveSub = chat.watchNew(resolved, since: newest).listen((fresh) {
      if (!mounted) return;
      final beforeIds = roomMessages.map((m) => m.id).toSet();
      var addedForeign = false;
      var addedAi = false;
      // Why: capture before setState — a tall AI bubble grows maxScrollExtent
      // and would otherwise look like the member had scrolled up.
      final wasAtNewest = _isAtNewest();
      final self = FirebaseAuth.instance.currentUser?.uid;
      setState(() {
        var next = List<RoomMessage>.from(roomMessages);
        for (final m in fresh) {
          final isNew = !beforeIds.contains(m.id);
          if (isNew &&
              self != null &&
              m.authorId != self &&
              !m.fromAi &&
              !m.isSystem) {
            addedForeign = true;
          }
          if (isNew && m.fromAi) {
            addedAi = true;
          }
          next = mergeMessagesById(next, m);
        }
        roomMessages = sortRoomMessages(next);
      });
      unawaited(_syncLiveAuthorPhotos());
      // Why: while waiting on a guide reply, stick even if the thinking/user
      // bubble briefly moved the viewport off the absolute bottom.
      if (addedAi && widget.tabActive && (wasAtNewest || guideThinking)) {
        _scrollToBottom();
        _maybeMarkCurrentRoomRead();
      }
      if (!addedForeign) return;
      if (!widget.tabActive) {
        // Why: tone comes from AppShell when unread room count rises — playing
        // here too would double-chime the same foreign post.
        _arrivedUnreadWhileAway = true;
        return;
      }
      if (wasAtNewest) {
        _maybeMarkCurrentRoomRead();
      } else if (mounted) {
        setState(() => _newMessagesBelow = true);
        _playMessageSoundIfNeeded();
      }
    });
    // Why: a reply deep link may have arrived while this room was still loading.
    unawaited(_consumeChatFocus());
  }

  /// Background Firestore refresh after a warm-cache switch (stale-while-revalidate).
  Future<void> _refreshRoomPageInBackground(String resolved, int epoch) async {
    try {
      final page = await chat.loadRecent(resolved);
      if (!mounted || epoch != _restoreEpoch || roomId != resolved) return;
      final pendingLocal =
          roomMessages.where((m) => m.isLocalOptimistic).toList();
      var chrono = sortRoomMessages(page);
      for (final local in pendingLocal) {
        chrono = sortRoomMessages(mergeMessagesById(chrono, local));
      }
      setState(() => roomMessages = chrono);
      unawaited(_syncLiveAuthorPhotos());
    } catch (e) {
      debugPrint('chat_room_bg_refresh_failed: ${e.runtimeType}');
    }
  }

  Future<void> _loadOlder() async {
    final id = roomId;
    if (id == null || roomMessages.isEmpty) return;
    // Why: older messages are added above, so keep the message on screen
    // where it is instead of letting the thread shift under the reader.
    final keepInView = scrollController.hasClients
        ? _topVisibleMessageId()
        : null;
    setState(() => loadingRoom = true);
    try {
      final oldest = roomMessages.first;
      final all = await chat.loadOlder(id, before: oldest);
      if (!mounted || roomId != id) return;
      final known = roomMessages.map((m) => m.id).toSet();
      final addedNothing = all.every((m) => known.contains(m.id));
      setState(() {
        roomMessages = sortRoomMessages(all);
        if (addedNothing) _reachedRoomStart = true;
      });
      unawaited(_syncLiveAuthorPhotos());
      if (keepInView != null && !addedNothing) {
        // Why: the re-anchoring jumps must not trigger another page load.
        _positionRestored = false;
        _scrollToMessage(
          keepInView,
          alignment: 0,
          animate: false,
          onDone: () {
            if (mounted && roomId == id) _positionRestored = true;
          },
        );
      }
    } finally {
      if (mounted) setState(() => loadingRoom = false);
    }
  }

  void _maybeNudgeToProfile() {
    final session = widget.session;
    if (!session.needsRegistration || session.profileRegistrationNudgeShown) {
      return;
    }
    session.markProfileRegistrationNudgeShown();
    // Why: transcript-only nudges are easy to miss; TopNotice shows and clears.
    ProfileGateNotices.show(
      context,
      session: session,
      reason: ProfileGateReason.joinCommunity,
    );
  }

  /// Community room picked without government ID — stay private, explain why,
  /// and let the setup assistant collect ID or send them to Settings.
  Future<void> _beginCommunityIdentityAssist({
    bool userInitiated = true,
  }) async {
    final session = widget.session;
    setState(() => _communityIdAssist = true);
    ProfileGateNotices.show(
      context,
      session: session,
      reason: ProfileGateReason.joinCommunity,
    );
    if (session.canUsePrivateAi && !_inPrivateAiChat) {
      await _enterPrivateAiChat(userInitiated: userInitiated);
      if (!mounted) return;
    }
    const assistText =
        'You are about to interact with other people in community chat. '
        'It is important we identify you — with your passport, driving licence, '
        'or NIN for your primary country — to protect you and others.\n\n'
        'You can reply here with the ID details for your chosen path and I will '
        'save them into Settings for you, or open Profile and finish verification '
        'yourself. Private AI stays available meanwhile.';
    final alreadyPrompted = session.communityMessages
        .where((m) => m.fromAi)
        .any((m) => m.text.contains('identify you'));
    if (alreadyPrompted) return;
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(
          GuideCompanion.general,
          hitl: false,
        ),
        text: assistText,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: GuideCompanion.general,
        appActions: const [
          {'target': 'profile.completion', 'label': 'Open Profile'},
        ],
      ),
    );
    setState(() {});
    _scrollToBottom();
  }

  /// Private setup chat: never published to a room and not charged to the
  /// member's free AI credits (server `setup` surface).
  Future<void> _askSetupAssistant(String text) async {
    final session = widget.session;
    final allowed = await ensureAiConsent(context: context, rag: rag);
    if (!mounted) return;
    if (!allowed) {
      controller.clear();
      _clearComposerDraft();
      session.addCommunityMessage(
        ChatLine(
          author: 'You',
          text: text,
          corridor: session.corridor,
          at: DateTime.now(),
        ),
      );
      session.addCommunityMessage(
        ChatLine(
          author: CompanionRouter.authorLabel(
            GuideCompanion.general,
            hitl: false,
          ),
          text: AiConsentCopy.declined,
          corridor: session.corridor,
          at: DateTime.now(),
          fromAi: true,
          companion: GuideCompanion.general,
        ),
      );
      _scrollToBottom();
      return;
    }

    final history = session.communityMessages
        .where((m) => m.author != 'gudgide AI Security')
        .toList()
        .reversed
        .take(6)
        .toList()
        .reversed
        .map(
          (m) => <String, String>{
            'role': m.fromAi ? 'model' : 'user',
            'text': m.text,
          },
        )
        .toList();

    controller.clear();
    _clearComposerDraft();
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
    setState(() {
      lookingDown = false;
      guideThinking = true;
    });
    _scrollToBottom();

    final reply = await rag.ask(
      text,
      context: RagAskContext(
        surface: kSetupSurface,
        corridor: session.corridor == Corridor.nigeria ? 'NG' : 'UK',
        pathway: session.pathway?.name,
        history: history,
      ),
    );
    if (!mounted) return;

    if (reply.profileChanges.isNotEmpty) {
      // Why: the server wrote the profile directly. Reload it so the identity
      // percentage moves, then lean-write that percentage only — never a full
      // persistProfile (guide wipe / locked-field risk).
      final auth = AuthService();
      try {
        await auth.loadProfileInto(session);
        await auth.persistIdentityLevelForChat(session);
      } catch (e, st) {
        debugPrint(
          'setup_refresh_failed fields=${reply.profileChanges} '
          'identity=${session.identityLevel}: $e\n$st',
        );
      }
      if (!mounted) return;
    }

    BotPresence.maybeOf(context)?.setMoodFromText(reply.text);
    session.addCommunityMessage(
      ChatLine(
        author: CompanionRouter.authorLabel(reply.companion, hitl: reply.hitl),
        text: reply.text,
        corridor: session.corridor,
        at: DateTime.now(),
        fromAi: true,
        companion: reply.companion,
        appActions: reply.appActions,
      ),
    );
    setState(() => guideThinking = false);
    _scrollToBottom();
  }

  /// Opens Firestore Private AI (`pai_{uid}`); intro is seeded server-side.
  Future<void> _enterPrivateAiChat({bool userInitiated = true}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to open Private AI')),
      );
      return;
    }
    final corridor = corridorCode(widget.session.corridor);
    String resolved;
    try {
      resolved = await chat.ensurePrivateAiRoom(
        ownerUid: uid,
        corridor: corridor,
      );
    } catch (e) {
      if (mounted) {
        _showPrivateAiOpenFailure(e);
      }
      return;
    }
    if (!mounted) return;

    await _liveSub?.cancel();
    _anchorTimer?.cancel();
    _saveReadingPosition();
    unawaited(_flushComposerDraft());
    _composerDraftReady = false;
    _composerDraftTimer?.cancel();
    final epoch = ++_restoreEpoch;
    final cached = chat.cachedPage(resolved) ?? const <RoomMessage>[];
    final cacheWarm = cached.isNotEmpty;
    setState(() {
      _positionRestored = false;
      _reachedRoomStart = false;
      if (userInitiated) _userPickedRoom = true;
      roomId = resolved;
      _replyingTo = null;
      roomMessages = List<RoomMessage>.from(cached);
      loadingRoom = !cacheWarm;
      _newMessagesBelow = false;
      controller.clear();
      lookingDown = false;
      _clearExpandPanels();
      _cautionBypassDraft = null;
    });
    unawaited(_restoreComposerDraft());

    final pendingLocal =
        roomMessages.where((m) => m.isLocalOptimistic).toList();
    List<RoomMessage> page;
    if (cacheWarm) {
      page = cached;
      unawaited(_refreshRoomPageInBackground(resolved, epoch));
    } else {
      page = await chat.loadRecent(resolved);
      if (!mounted || epoch != _restoreEpoch) return;
    }
    var chrono = sortRoomMessages(page);
    for (final local in pendingLocal) {
      chrono = sortRoomMessages(mergeMessagesById(chrono, local));
    }
    final newest = chrono.isEmpty ? DateTime.now() : chrono.last.createdAt;
    setState(() {
      roomMessages = chrono;
      loadingRoom = false;
      _positionRestored = true;
      _reachedRoomStart = true;
    });
    unawaited(_syncLiveAuthorPhotos());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_restoreReadingPosition(resolved, epoch));
    });
    WidgetsBinding.instance.scheduleFrame();
    _liveSub = chat.watchNew(resolved, since: newest).listen((fresh) {
      if (!mounted) return;
      final beforeIds = roomMessages.map((m) => m.id).toSet();
      var addedForeign = false;
      var addedAi = false;
      final wasAtNewest = _isAtNewest();
      final self = FirebaseAuth.instance.currentUser?.uid;
      setState(() {
        var next = List<RoomMessage>.from(roomMessages);
        for (final m in fresh) {
          final isNew = !beforeIds.contains(m.id);
          if (isNew &&
              self != null &&
              m.authorId != self &&
              !m.fromAi &&
              !m.isSystem) {
            addedForeign = true;
          }
          if (isNew && m.fromAi) {
            addedAi = true;
          }
          next = mergeMessagesById(next, m);
        }
        roomMessages = sortRoomMessages(next);
      });
      unawaited(_syncLiveAuthorPhotos());
      // Why: while waiting on a guide reply, stick even if the thinking/user
      // bubble briefly moved the viewport off the absolute bottom.
      if (addedAi && widget.tabActive && (wasAtNewest || guideThinking)) {
        _scrollToBottom();
        _maybeMarkCurrentRoomRead();
      } else if (addedForeign && widget.tabActive && !wasAtNewest) {
        setState(() => _newMessagesBelow = true);
      } else if (addedForeign && widget.tabActive && wasAtNewest) {
        _scrollToBottom();
        _maybeMarkCurrentRoomRead();
      }
    });
  }

  Future<void> _attachChatMedia() async {
    final id = roomId;
    if (_attachBusy ||
        guideThinking ||
        id == null ||
        id.isEmpty ||
        (_useRooms && !_canWriteCurrentRoom && !_inPrivateAiChat)) {
      return;
    }
    setState(() => _attachBusy = true);
    try {
      // Why: paperclip saves into Workspace Documents (same vault as Documents
      // UI) — Scan / photo / video / gallery / PDF, not chat-only Storage.
      final result = await JourneyChatDocumentAttach.promptAndUpload(
        context,
        session: widget.session,
      );
      if (!mounted) return;
      setState(() => _attachBusy = false);
      if (result == null) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.confirmationLabel)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _attachBusy = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not attach: $e')),
      );
    }
  }

  Future<void> _send() async {
    final text = controller.text.trim();
    final pending = _pendingMedia;
    if (text.isEmpty && pending == null) return;
    final session = widget.session;

    if (session.vpnLocked) {
      TopNoticeMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Disable VPN to continue')));
      return;
    }

    if (_useRooms && !_canWriteCurrentRoom) {
      final room = _currentRoom;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            room == null
                ? 'This room is read-only for your Journey stage'
                : readOnlyReason(room, isPlus: _canAccessJourneyChat),
          ),
        ),
      );
      return;
    }

    if (session.banned) {
      TopNoticeMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(kBannedChatNotice)));
      return;
    }

    // Why: account-ready Private AI posts to the PAI room; only account-basics
    // gaps or an active community-ID assist use the setup surface.
    final useSetupAssistant = session.needsAccountBasics ||
        _communityIdAssist ||
        (!_inPrivateAiChat && !session.canJoinCommunityChat);
    if (useSetupAssistant) {
      // Why: media attach is room-only; setup assistant needs text.
      if (text.isEmpty) return;
      _maybeNudgeToProfile();
      await _askSetupAssistant(text);
      if (!mounted) return;
      if (session.canJoinCommunityChat) {
        setState(() => _communityIdAssist = false);
      }
      return;
    }

    // Why: expand caution under the composer (not a second modal) so members
    // can edit; soft-risk Send anyway posts as a red bubble.
    var caution = ModerationService.assessSendCaution(text);
    // Why: allowed mentors should not be warned for legitimate mentorship posts.
    final mentorshipAllowed =
        FeatureFlags.advisors && session.canOfferMentorship;
    if (caution?.kind == MessageCautionKind.mentorship && mentorshipAllowed) {
      caution = null;
    }
    var cautionAcknowledged = false;
    String? cautionKind;
    if (caution != null && _cautionBypassDraft != text) {
      setState(() {
        _pendingCaution = caution;
        _pendingCautionDraft = text;
        _tagBrowse = null;
        _inlineReportMessage = null;
        _inlineAiReportText = null;
      });
      return;
    }
    if (caution != null && _cautionBypassDraft == text) {
      cautionAcknowledged = caution.marksRedBubble;
      cautionKind = caution.kind.name;
      _cautionBypassDraft = null;
      setState(_clearExpandPanels);
    }

    if (ModerationService.looksLikeContactExfil(text)) {
      controller.clear();
      _clearComposerDraft();
      setState(() => lookingDown = false);
      final strike = await moderation.reportViolation(
        text: text,
        roomId: roomId ?? 'community',
      );
      if (!mounted) return;
      if (strike != null) session.applyStrikeResult(strike);
      // Why: if the server could not be reached the message is still blocked,
      // but no strike is claimed — the server is the only place that counts.
      final securityText = strike?.notice.isNotEmpty == true
          ? strike!.notice
          : 'Sharing contact details or moving conversations off-platform is '
                'not allowed. Your message was not sent.';
      BotPresence.maybeOf(context)?.setMoodFromText(securityText);
      session.addCommunityMessage(
        ChatLine(
          author: 'gudgide AI Security',
          text: securityText,
          corridor: session.corridor,
          at: DateTime.now(),
          fromAi: true,
        ),
      );
      setState(() {});
      return;
    }

    // Why: paid mentorship is a human advice feature, hidden in v1 — nobody may
    // post mentorship or paid offers until FeatureFlags.advisors is back on.
    final mentorshipBlocked =
        ModerationService.looksLikeMentorshipOffer(text) &&
        (!FeatureFlags.advisors || !session.canOfferMentorship);
    if (mentorshipBlocked) {
      if (!FeatureFlags.advisors) {
        TopNoticeMessenger.of(context).showSnackBar(
          inlineNoticeSnackBar(
            context,
            message:
                'Mentorship and paid offers are not available in community chat yet.',
            kind: InlineNoticeKind.info,
          ),
        );
        return;
      }
      if (!session.canJoinCommunityChat) {
        ProfileGateNotices.show(
          context,
          session: session,
          reason: ProfileGateReason.postInChat,
        );
        return;
      }
      TopNoticeMessenger.of(context).showSnackBar(
        inlineNoticeSnackBar(
          context,
          message:
              'Finish catching up on skipped Journey stages before posting mentorship or paid offers.',
          kind: InlineNoticeKind.error,
        ),
      );
      return;
    }

    // Sovereign: paid mentorship language allowed when credibility ready.
    if (text.isNotEmpty) {
      BotPresence.maybeOf(context)?.setMoodFromText(text);
    }
    final mediaToSend = pending == null ? const <ChatMediaItem>[] : [pending];
    controller.clear();
    _clearComposerDraft();
    setState(() {
      lookingDown = false;
      _pendingMedia = null;
    });

    // AI-first community: one room timeline. Peer posts always; guide replies
    // when the message is a question / @gudgide (server also audits advice).
    if (_useRooms && roomId != null) {
      try {
        final corridor = corridorCode(session.corridor);
        final room = chatRoomById(roomId!, corridor: corridor);
        final replyTarget = _replyingTo;
        final selfUid = FirebaseAuth.instance.currentUser?.uid ?? '';
        final mentionUids = resolveMentionUids(
          text: text,
          handleToAuthorId: memberHandleAuthorIds(roomMessages),
          selfAuthorId: selfUid,
        );
        final sent = await chat.sendMessage(
          roomId: roomId!,
          text: text,
          session: session,
          room: room,
          priority: session.profile.reputation.tier != ReputationTier.member,
          replyTo: replyTarget == null
              ? null
              : ReplyRef.fromMessage(replyTarget),
          mentions: mentionUids,
          cautionAcknowledged: cautionAcknowledged,
          cautionKind: cautionKind,
          media: mediaToSend,
        );
        if (!mounted) return;
        setState(() {
          _replyingTo = null;
          final byId = {for (final m in roomMessages) m.id: m};
          byId[sent.id] = sent;
          roomMessages = sortRoomMessages(byId.values.toList());
        });
        _scrollToBottom();
        _maybeMarkCurrentRoomRead();

        // Why: Private AI always asks the guide; Lounge needs @gudgide;
        // Journey keeps AI-first question replies. Staff replies in another
        // member's Private AI do not auto-trigger the guide (human takeover).
        final isStaffHat = session.roles.contains('staff') ||
            session.roles.contains('superAdmin');
        final privateOwner = privateAiOwnerUid(roomId);
        final privateAiStaffTakeover = room != null &&
            room.isPrivateAi &&
            isStaffHat &&
            privateOwner != null &&
            privateOwner != selfUid;
        final wantsGuide = text.isEmpty
            ? false
            : privateAiStaffTakeover
                ? false
                : room != null && room.isPrivateAi
                    ? true
                    : room != null && room.isLounge
                        ? RagClient.wantsLoungeGuideReply(text)
                        : RagClient.wantsCommunityGuideReply(text);
        if (wantsGuide) {
          await _askGuideInRoom(text);
        }
      } catch (e) {
        if (mounted) {
          TopNoticeMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Could not send: $e')));
        }
      }
      return;
    }

    // Pre-room fallback (registration incomplete) — local transcript only.
    session.addCommunityMessage(
      ChatLine(
        author: 'You',
        text: text,
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
  }

  /// Cancels an in-flight stick-to-bottom chain when a newer scroll is requested.
  int _stickBottomEpoch = 0;

  /// Pins the thread to the newest messages across several layout frames.
  ///
  /// Why: AiMessageText / citations / keyboard inset grow [maxScrollExtent]
  /// after the bubble mounts; two jumps left tall AI replies below the fold
  /// and forced a manual swipe up.
  void _scrollToBottom() {
    final epoch = ++_stickBottomEpoch;
    _stickToBottom(epoch: epoch);
  }

  void _stickToBottom({
    required int epoch,
    int attempt = 0,
    double? lastExtent,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || epoch != _stickBottomEpoch) return;
      if (!scrollController.hasClients) return;
      final extent = scrollController.position.maxScrollExtent;
      scrollController.jumpTo(extent);
      const maxAttempts = 10;
      final settled =
          lastExtent != null && (extent - lastExtent).abs() < 0.5;
      // Why: always give at least a few frames for lazy list item build.
      if (attempt >= maxAttempts || (settled && attempt >= 2)) return;
      _stickToBottom(
        epoch: epoch,
        attempt: attempt + 1,
        lastExtent: extent,
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _askGuideInRoom(String text) async {
    final session = widget.session;
    final id = roomId;
    if (id == null || !_canWriteCurrentRoom) return;
    final allowed = await ensureAiConsent(context: context, rag: rag);
    if (!mounted) return;
    if (!allowed) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AiConsentCopy.declined)),
      );
      return;
    }
    final replyClientId = 'ai-guide-${DateTime.now().millisecondsSinceEpoch}';
    setState(() => guideThinking = true);
    _scrollToBottom();

    // Why: when the client already knows allowance is 0, post the durable
    // quota bubble immediately — avoids a silent SnackBar-only failure and
    // a wasted Functions round-trip.
    final now = DateTime.now();
    final tier = _aiMeterTier;
    if (AiAllowance.creditsLeft(tier, _aiUsage, now: now) <= 0) {
      if (!mounted) return;
      setState(() => guideThinking = false);
      _postGuideQuotaMessage(
        id: id,
        replyClientId: replyClientId,
        text: AiAllowance.exhaustedGuideCopy(tier),
        companion: GuideCompanion.general,
      );
      return;
    }

    try {
      final history = roomMessages
          .where((m) => m.text.trim().isNotEmpty)
          .toList()
          .reversed
          .take(6)
          .toList()
          .reversed
          .map(
            (m) => <String, String>{
              'role': m.fromAi || m.isSystem ? 'model' : 'user',
              'text': m.text,
            },
          )
          .toList();

      final reply = await rag.ask(
        text,
        context: RagAskContext(
          surface: 'community',
          corridor: session.corridor == Corridor.nigeria ? 'NG' : 'UK',
          pathway: session.pathway?.name,
          readinessStage: session.readinessStage,
          journeyEntryStageId: session.journeyEntryStageId,
          passportNationality: session.travelPassportNationality,
          nationalities: session.nationalities,
          travelPassportNationality: session.travelPassportNationality,
          travelPassportNationalities: session.travelPassports,
          currentResidenceCountry: session.currentResidenceCountry,
          destinationCountry: session.destinationCountry,
          householdStatus: session.householdStatus?.name,
          futureFamilySponsorship: session.futureFamilySponsorship?.name,
          locationContextNote: session.locationContextNote,
          history: history,
          roomId: id,
          replyClientId: replyClientId,
        ),
      );
      if (!mounted) return;
      setState(() {
        guideThinking = false;
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      BotPresence.maybeOf(context)?.setMoodFromText(reply.text);

      // Why: quota is still a guide bubble (RagClient builds it). SnackBar-only
      // made exhausted Free feel like the AI ignored them.
      final body = reply.hitl && reply.escalationId != null
          ? '${reply.text}\n\nSupport ticket: ${reply.escalationId}'
          : reply.text;
      if (body.trim().isEmpty) return;

      // Why: quota copy embeds `[Plan](app:plan.home)` as an underlined chat
      // link — skip ActionChip stack so it reads as a normal guide reply.
      final appActions =
          reply.mode == 'quota' ? const <Map<String, String>>[] : reply.appActions;

      final serverId = reply.roomMessageId?.trim();
      final guideLine = RoomMessage(
        id: (serverId != null && serverId.isNotEmpty)
            ? serverId
            : 'local-ai-$replyClientId',
        authorId: 'gudgide_ai',
        text: body,
        createdAt: DateTime.now().toUtc(),
        status: 'active',
        clientId: reply.replyClientId?.trim().isNotEmpty == true
            ? reply.replyClientId!.trim()
            : replyClientId,
        fromAi: true,
        citations: reply.citations,
        appActions: appActions,
        nametag: AuthorNametag(
          displayName: CompanionRouter.authorLabel(
            reply.companion,
            hitl: reply.hitl,
          ),
          trustScore: 99,
          topBadge: 'Guide',
        ),
      );
      chat.upsertCached(id, guideLine);
      setState(() {
        roomMessages = sortRoomMessages(
          mergeMessagesById(roomMessages, guideLine),
        );
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        setState(() => guideThinking = false);
        TopNoticeMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Guide reply failed: $e')));
      }
    }
  }

  /// Durable in-thread quota notice (client short-circuit when usage is 0).
  void _postGuideQuotaMessage({
    required String id,
    required String replyClientId,
    required String text,
    required GuideCompanion companion,
  }) {
    BotPresence.maybeOf(context)?.setMoodFromText(text);
    final guideLine = RoomMessage(
      id: 'local-ai-$replyClientId',
      authorId: 'gudgide_ai',
      text: text,
      createdAt: DateTime.now().toUtc(),
      status: 'active',
      clientId: replyClientId,
      fromAi: true,
      nametag: AuthorNametag(
        displayName: CompanionRouter.authorLabel(companion, hitl: false),
        trustScore: 99,
        topBadge: 'Guide',
      ),
    );
    chat.upsertCached(id, guideLine);
    setState(() {
      roomMessages = sortRoomMessages(
        mergeMessagesById(roomMessages, guideLine),
      );
    });
    _scrollToBottom();
  }

  /// Avatar tap: own messages open the editable Progress Card; another member's
  /// open a read-only card from their message nametag. AI/system lines and
  /// messages without a nametag have no card.
  VoidCallback? _cardOpener(RoomMessage m, String? uid) {
    if (m.fromAi || m.isSystem) return null;
    if (uid != null && m.authorId == uid) {
      return () => PlayerCardSheet.open(
        context,
        session: widget.session,
        photoBytes: widget.session.profilePhotoBytes,
      );
    }
    final tag = m.nametag;
    if (tag == null) return null;
    return () => MemberCardSheet.open(
      context,
      authorId: m.authorId,
      nametag: tag,
      profiles: _publicProfiles,
      nametagVerified: m.nametagVerified,
      onReply: uid != null && _canWriteCurrentRoom
          ? () => _startReply(m)
          : null,
      reportMessage: uid != null && roomId != null && !_inPrivateAiChat
          ? m
          : null,
      reportRoomId: uid != null && !_inPrivateAiChat ? roomId : null,
      reportBlockerUid: uid != null && !_inPrivateAiChat ? uid : null,
      reports: uid != null && !_inPrivateAiChat ? _memberReports : null,
      onReportComplete: (outcome) => _finishReport(outcome, m),
    );
  }

  void _finishReport(MemberReportOutcome outcome, RoomMessage m) {
    setState(() {
      _hiddenByReport.add(m.id);
      if (outcome == MemberReportOutcome.blocked) {
        _blockedAuthorIds = {..._blockedAuthorIds, m.authorId};
      }
      _clearExpandPanels();
    });
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          outcome == MemberReportOutcome.blocked
              ? 'Member blocked. You will not see their messages.'
              : 'Thank you. The team will review this report.',
        ),
      ),
    );
  }

  void _openReport(RoomMessage m, String? blockerUid) {
    final room = roomId;
    if (room == null || blockerUid == null || _inPrivateAiChat) return;
    setState(() {
      _inlineReportMessage = m;
      _inlineAiReportText = null;
      _tagBrowse = null;
      _pendingCaution = null;
      _pendingCautionDraft = null;
    });
  }

  void _openAiReport(String replyText) {
    setState(() {
      _inlineAiReportText = replyText;
      _inlineReportMessage = null;
      _tagBrowse = null;
      _pendingCaution = null;
      _pendingCautionDraft = null;
    });
  }

  void _onCautionOutcome(MessageCautionOutcome outcome) {
    final draft = _pendingCautionDraft;
    if (outcome == MessageCautionOutcome.edit || draft == null) {
      setState(() {
        _pendingCaution = null;
        _pendingCautionDraft = null;
      });
      return;
    }
    setState(() {
      _cautionBypassDraft = draft;
      _pendingCaution = null;
      _pendingCautionDraft = null;
    });
    unawaited(_send());
  }

  Future<void> _react(RoomMessage m, String type) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || m.authorId == uid || roomId == null) return;
    final key = '${m.id}:$type';
    // Why: Path A — "Verified" reads like assurance/advice; provenance framing is safer.
    final label = type == 'verified' ? 'Checked' : 'Helpful';
    if (_givenReactions.containsKey(key)) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You already marked this $label')),
      );
      return;
    }
    // Why: count first, confirm after — the callable can take a second or two.
    setState(() => _givenReactions[key] = _serverReactionCount(m, type));
    try {
      final counted = await chat.react(
        roomId: roomId!,
        messageId: m.id,
        type: type,
      );
      if (!counted && mounted) setState(() => _givenReactions[key] = -1);
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              counted
                  ? 'Marked $label (+1 rep)'
                  : 'You already marked this $label',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('chat_react_failed room=$roomId message=${m.id} type=$type: $e');
      if (mounted) {
        setState(() => _givenReactions.remove(key));
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not mark $label. Try again.')),
        );
      }
    }
  }

  int _serverReactionCount(RoomMessage m, String type) =>
      type == 'verified' ? m.verifiedCount : m.helpfulCount;

  /// Count to show: the server's, plus this member's own tap until it lands.
  int _shownReactionCount(RoomMessage m, String type) {
    final server = _serverReactionCount(m, type);
    final baseline = _givenReactions['${m.id}:$type'];
    final awaitingServer = baseline != null && server <= baseline;
    return awaitingServer ? server + 1 : server;
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final headerCompanion = _headerCompanion;
    final verifying = session.needsRegistration;
    // Why: setup assistant for account basics, or after a community-ID gate —
    // account-ready Private AI stays a normal private room.
    final setupMode = !session.banned &&
        !session.vpnLocked &&
        (session.needsAccountBasics || _communityIdAssist);
    final privateAiMode = _inPrivateAiChat && !setupMode;
    final rooms =
        chat.roomsFor(session.corridor, isPlus: _canAccessJourneyChat);
    // Why: the standing "how to behave" tip lives in the AI rules message at
    // the top of the room; only a state that changes what the member can do
    // keeps a line under the header.
    // Why: Private AI already says privacy in the intro + room tile — no
    // Community Lounge banner under the header.
    final stateNoticeKey = setupMode
        ? 'setup'
        : privateAiMode
        ? null
        : verifying
        ? 'verify'
        : _useRooms && !_canWriteCurrentRoom
        ? 'readonly:${roomId ?? _currentRoom?.id ?? ''}'
        : null;
    final stateNoticeRaw = setupMode
        ? (_communityIdAssist
            ? 'Community verification — only you see this. Tell me your ID details for Settings, or open Profile yourself. Not shared with the community.'
            : 'Private setup help — only you see this chat. It is not shared with the community and does not use your free AI credits.')
        : privateAiMode
        ? null
        : verifying
        ? 'Government ID unlocks peer community chat — finish on Profile when you are ready to meet others.'
        : _useRooms && !_canWriteCurrentRoom
        ? (_currentRoom == null
              ? 'This room is read-only for your Journey stage.'
              : '${readOnlyReason(_currentRoom!, isPlus: _canAccessJourneyChat)}${_canAccessJourneyChat ? '. You can read for inspiration — post when you reach this phase.' : '.'}')
        : null;
    final stateNotice = stateNoticeRaw != null &&
            stateNoticeKey != null &&
            _dismissedStateNoticeKey != stateNoticeKey
        ? stateNoticeRaw
        : null;
    // Why: tags only mean something in the community room, not in private
    // AI / setup chat or while the composer is locked.
    final canTag =
        !setupMode &&
        !privateAiMode &&
        !verifying &&
        _useRooms &&
        _canWriteCurrentRoom &&
        !guideThinking;
    final composerToken = _composerToken;
    final suggestions = composerToken == null
        ? const <String>[]
        : composerSuggestions(
            composerToken,
            memberHandles: memberHandles(
              _visibleRoomMessages(),
              selfAuthorId: FirebaseAuth.instance.currentUser?.uid,
            ),
            topicTags: _topicTags,
          );

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return Column(
          children: [
            // Why: edge-to-edge picker holds avatar + room title + Feedback in
            // one wide control so the open list matches shell section width.
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
              child: _useRooms
                  ? StreamBuilder<Map<String, int>>(
                      stream: _watchUnreadByRoom(
                        corridor: session.corridor,
                        isPlus: _canAccessJourneyChat,
                      ),
                      initialData: const {},
                      builder: (context, unreadSnap) {
                        return _RoomPickerBar(
                          rooms: rooms,
                          selectedId: roomId,
                          userStage: _userStageNumber,
                          isPlus: _canAccessJourneyChat,
                          homeRoomId: chat.defaultRoomIdFor(
                            session.corridor,
                            stageNumber: _userStageNumber,
                            isPlus: _canAccessJourneyChat,
                          ),
                          unreadByRoom: unreadSnap.data ?? const {},
                          onSelect: (id) => _switchRoom(id),
                          leading: BotAvatar(
                            shape: CompanionRouter.shapeFor(headerCompanion),
                            size: 40,
                            lookingDown: lookingDown,
                            animate: true,
                          ),
                          trailing: [
                            if (guideThinking)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                            if (FeatureFlags.advisors &&
                                (session.profile.reputation.tier ==
                                        ReputationTier.gold ||
                                    session.profile.reputation.tier ==
                                        ReputationTier.sovereign))
                              IconButton(
                                tooltip: 'Ask a human advisor (Gold+)',
                                onPressed: () async {
                                  final messenger =
                                      TopNoticeMessenger.of(context);
                                  try {
                                    await chat.requestHitlPing(
                                      reason: 'contributor_hitl',
                                      snippet:
                                          'Gold Guide requested human support',
                                    );
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Support request sent to an advisor',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    messenger.showSnackBar(
                                      SnackBar(content: Text('$e')),
                                    );
                                  }
                                },
                                icon: const AppIcon(GudgideIcon.supportAgent),
                              ),
                            IconButton(
                              tooltip: 'Feedback',
                              onPressed: () =>
                                  showMenuFeedback(context, session, 'Chat'),
                              icon: const AppIcon(GudgideIcon.feedback),
                            ),
                          ],
                        );
                      },
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                      child: Row(
                        children: [
                          BotAvatar(
                            shape: CompanionRouter.shapeFor(headerCompanion),
                            size: 40,
                            lookingDown: lookingDown,
                            animate: true,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: verifying
                                ? Text(
                                    'Community · Registration needed',
                                    style: GudGideChromeText.pageTitle(context),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          IconButton(
                            tooltip: 'Feedback',
                            onPressed: () =>
                                showMenuFeedback(context, session, 'Chat'),
                            icon: const AppIcon(GudgideIcon.feedback),
                          ),
                        ],
                      ),
                    ),
            ),
            if (verifying)
              Material(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    'Identity ${session.identityLevel}%. '
                    '${session.profile.identityGapSentence(session.corridor) ?? 'Open Profile to finish verification.'}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
            if (session.vpnLocked)
              ColoredBox(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'VPN detected. Disable VPN to unlock the app.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => session.setVpnLocked(false),
                        child: const Text('I disabled VPN'),
                      ),
                    ],
                  ),
                ),
              ),
            if (stateNotice != null && stateNoticeKey != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                // Why: soft chrome hid “finish your profile”; same success/error
                // banner tokens as Settings InlineNotice so both guides stay readable.
                // Why: Close is required — without onClose only the leading error
                // glyph shows and looks like a dead X.
                child: InlineNoticeBanner(
                  notice: InlineNotice(
                    id: 'chat-profile-gate',
                    slotId: 'chat-profile-gate',
                    kind: setupMode
                        ? InlineNoticeKind.info
                        : InlineNoticeKind.error,
                    message: stateNotice,
                    createdAt: DateTime.now(),
                  ),
                  onClose: () => setState(
                    () => _dismissedStateNoticeKey = stateNoticeKey,
                  ),
                ),
              ),
            Expanded(
              // Why: community-ID / account setup writes to the private
              // transcript — keep that visible even when PAI rooms are unlocked.
              child: (!_useRooms || setupMode)
                  ? _aiTranscriptList(context)
                  : _roomList(context),
            ),
            if (_workspaceActions.isNotEmpty)
              WorkspaceActionCard(
                actions: _workspaceActions,
                onChanged: () => setState(() {}),
              ),
            if (_replyingTo != null)
              _ReplyPreviewBar(
                target: _replyingTo!,
                onCancel: () => setState(() => _replyingTo = null),
              ),
            // Why: expand under the trigger — never stack a second modal sheet.
            if (_pendingCaution != null && _pendingCautionDraft != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: MessageCautionPanel(
                  caution: _pendingCaution!,
                  draft: _pendingCautionDraft!,
                  onOutcome: _onCautionOutcome,
                ),
              ),
            if (_inlineReportMessage != null &&
                roomId != null &&
                FirebaseAuth.instance.currentUser?.uid != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: MemberReportForm(
                      message: _inlineReportMessage!,
                      roomId: roomId!,
                      blockerUid: FirebaseAuth.instance.currentUser!.uid,
                      reports: _memberReports,
                      compact: true,
                      onCancel: () => setState(_clearExpandPanels),
                      onComplete: (outcome) =>
                          _finishReport(outcome, _inlineReportMessage!),
                    ),
                  ),
                ),
              ),
            if (_inlineAiReportText != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: AiReplyReportForm(
                      replyText: _inlineAiReportText!,
                      reports: _memberReports,
                      onCancel: () => setState(_clearExpandPanels),
                      onComplete: (sent) {
                        setState(_clearExpandPanels);
                        if (sent) {
                          TopNoticeMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Thank you. The team will review this report.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ),
            if (_tagBrowse != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: TagSearchPanel(
                      trigger: _tagBrowse!,
                      memberHandles: memberHandles(
                        _visibleRoomMessages(),
                        selfAuthorId: FirebaseAuth.instance.currentUser?.uid,
                      ),
                      topicTags: _topicTags,
                      onCancel: () => setState(() => _tagBrowse = null),
                      onPick: (value) => _applyTagPick(_tagBrowse!, value),
                    ),
                  ),
                ),
              ),
            if (composerToken != null && suggestions.isNotEmpty)
              _ComposerSuggestionBar(
                trigger: composerToken.trigger,
                suggestions: suggestions,
                onPick: (value) => _applySuggestion(composerToken, value),
              ),
            if (_pendingMedia != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        _pendingMedia!.downloadUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(Icons.image_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Photo attached',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove photo',
                      onPressed: guideThinking
                          ? null
                          : () => setState(() => _pendingMedia = null),
                      icon: const AppIcon(GudgideIcon.close, size: 20),
                    ),
                  ],
                ),
              ),
            if (_aiUsageComposerBanner() case final banner?) banner,
            Padding(
              key: CoachTourTargets.chatComposer,
              // Why: with the keyboard up the input sits flush on it; the
              // bigger gap only clears the floating nav when it is down.
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                keyboardAwareGap(context, resting: 12),
              ),
              child: Row(
                children: [
                  Builder(
                    builder: (context) {
                      final canWrite = (setupMode ||
                              privateAiMode ||
                              (!verifying &&
                                  (!_useRooms || _canWriteCurrentRoom))) &&
                          !guideThinking;
                      final canAttach = canWrite &&
                          _useRooms &&
                          roomId != null &&
                          !_attachBusy;
                      return IconButton(
                        tooltip: _attachBusy
                            ? 'Uploading…'
                            : 'Attach to Documents',
                        onPressed: canAttach
                            ? () => unawaited(_attachChatMedia())
                            : null,
                        icon: _attachBusy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const AppIcon(GudgideIcon.attachment, size: 22),
                      );
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: composerFocus,
                      maxLength: 2000,
                      buildCounter: nearLimitCounter,
                      enabled:
                          (setupMode ||
                              privateAiMode ||
                              (!verifying &&
                                  (!_useRooms || _canWriteCurrentRoom))) &&
                          !guideThinking,
                      onChanged: (v) =>
                          setState(() => lookingDown = v.isNotEmpty),
                      decoration: InputDecoration(
                        hintText: setupMode
                            ? 'Ask for help finishing your profile…'
                            : privateAiMode
                            ? 'Ask gudgide privately…'
                            : verifying
                            ? 'Complete Profile to unlock community…'
                            : _useRooms && !_canWriteCurrentRoom
                            ? (_currentRoom == null
                                  ? 'Read-only for your Journey stage'
                                  : readOnlyReason(
                                      _currentRoom!,
                                      isPlus: _canAccessJourneyChat,
                                    ))
                            : guideThinking
                            ? 'Guide is answering…'
                            : 'Message, @ to tag, # for topics',
                        suffixIcon: canTag
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Search members to @tag',
                                    onPressed: () =>
                                        _openTagSearch(ComposerTrigger.mention),
                                    icon: const Text('@'),
                                  ),
                                  IconButton(
                                    tooltip: 'Search topics to #tag',
                                    onPressed: () =>
                                        _openTagSearch(ComposerTrigger.topic),
                                    icon: const Text('#'),
                                  ),
                                ],
                              )
                            : null,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChatSendButton(
                    onPressed:
                        (!setupMode && verifying && !privateAiMode) ||
                            (_useRooms &&
                                !privateAiMode &&
                                !_canWriteCurrentRoom) ||
                            guideThinking ||
                            (controller.text.trim().isEmpty &&
                                _pendingMedia == null)
                        ? null
                        : _send,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _roomList(BuildContext context) {
    if (loadingRoom && roomMessages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    // Why: Free sees community tiles for unread; transcripts need Plus.
    final current = _currentRoom;
    if (_useRooms &&
        current != null &&
        !canOpenCommunityTranscript(
          room: current,
          isPlus: _canAccessJourneyChat,
        )) {
      return _PlusRoomNotice(
        room: current,
        onUpgrade: () => PlanScreen.open(context, widget.session),
      );
    }
    if (roomMessages.isEmpty) {
      final loungeEmpty = current?.isLounge == true;
      return RefreshIndicator(
        onRefresh: _refreshCurrentRoom,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            ..._introBubbles(isLounge: current?.isLounge == true),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text(
                loungeEmpty
                    ? 'No messages yet — share with the community, or ask '
                          '@gudgide (uses your starter AI credits). For stage-by-stage '
                          'help, continue in a Journey room with Plus.'
                    : 'No messages yet — ask @gudgide a question or share something '
                          'helpful. The AI guide stays active in this room.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final visible = _visibleRoomMessages();
    final intros = _introsForCurrentRoom();
    final highlightColor = Theme.of(context).colorScheme.primary
        .withValues(alpha: 0.12);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _refreshCurrentRoom,
          child: ListView.builder(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // Why: the first items are the pinned AI welcome and rules, so the room
            // opens with them.
            itemCount: visible.length + intros.length,
            itemBuilder: (context, i) {
              if (i < intros.length) return _introBubble(intros[i]);
              final m = visible[i - intros.length];
              final canReport =
                  uid != null && m.authorId != uid && !m.fromAi && !m.isSystem;
              // Why: diaspora briefs are AI openers — allow Reply so peers can
              // discuss; Report this reply remains the App Store 1.2 path.
              final canReplyToBrief =
                  uid != null &&
                  m.isDiasporaBrief &&
                  _canWriteCurrentRoom;
              final viewerIsStaff = widget.session.roles.contains('staff') ||
                  widget.session.roles.contains('superAdmin');
              final bubble = _RoomBubble(
                message: m,
                isMine: m.authorId == uid,
                viewerIsStaff: viewerIsStaff,
                sessionPhotoUrl: widget.session.profile.profilePhotoUrl,
                sessionPhotoBytes: widget.session.profilePhotoBytes,
                liveAuthorPhotoUrl: _liveAuthorPhotos[m.authorId] ?? '',
                onReactHelpful: () => _react(m, 'helpful'),
                onReactVerified: () => _react(m, 'verified'),
                helpfulCount: _shownReactionCount(m, 'helpful'),
                verifiedCount: _shownReactionCount(m, 'verified'),
                helpfulGiven: _givenReactions.containsKey('${m.id}:helpful'),
                verifiedGiven: _givenReactions.containsKey('${m.id}:verified'),
                onReport: canReport ? () => _openReport(m, uid) : null,
                onReply: (canReport || canReplyToBrief) && _canWriteCurrentRoom
                    ? () => _startReply(m)
                    : null,
                onReportReply: uid != null && m.fromAi && !m.isSystem
                    ? () => _openAiReport(m.text)
                    : null,
                onOpenCard: _cardOpener(m, uid),
                onOpenThread: !m.fromAi && !m.isSystem
                    ? () => unawaited(_openThread(m))
                    : null,
              );
              // Why: long-press is a shortcut to the same sheet as the visible Report button.
              final content = canReport
                  ? GestureDetector(
                      onLongPress: () => _openReport(m, uid),
                      child: bubble,
                    )
                  : bubble;
              // Why: the key lets a reply alert scroll here; the highlight fades out.
              return KeyedSubtree(
                key: _messageKeys.putIfAbsent(m.id, () => GlobalKey()),
                child: AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  decoration: BoxDecoration(
                    color: m.id == _highlightedMessageId
                        ? highlightColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: content,
                ),
              );
            },
          ),
        ),
        if (_newMessagesBelow)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Center(
              child: FilledButton.tonal(
                onPressed: _jumpToNewMessages,
                child: const Text('New messages ↓'),
              ),
            ),
          ),
      ],
    );
  }

  /// Welcome first, then the community rules — Lounge vs Journey copy.
  List<RoomMessage> _introsForCurrentRoom() => communityIntroMessages(
        isLounge: _currentRoom?.isLounge ?? false,
      );

  List<Widget> _introBubbles({required bool isLounge}) => [
        for (final m in communityIntroMessages(isLounge: isLounge))
          _introBubble(m),
      ];

  Widget _introBubble(RoomMessage m) => _RoomBubble(
    message: m,
    isMine: false,
    // Why: reactions and reports are hidden on AI lines, so these never fire.
    onReactHelpful: () {},
    onReactVerified: () {},
  );

  List<RoomMessage> _visibleRoomMessages() =>
      MemberReportService.visibleMessages(
        roomMessages,
        blockedAuthorIds: _blockedAuthorIds,
        hiddenMessageIds: _hiddenByReport,
      ).where(roomMessageShowsOnTimeline).toList();

  Future<void> _openThread(RoomMessage root) async {
    final room = roomId;
    if (room == null) return;
    await openChatThreadSheet(
      context: context,
      session: widget.session,
      chat: chat,
      roomId: room,
      root: root,
    );
  }

  Widget _aiTranscriptList(BuildContext context) {
    final session = widget.session;
    return ListView.builder(
      // Why: setup / pre-room AI chat shares `_scrollToBottom` with rooms —
      // without this controller the guide reply never enters the viewport.
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: session.communityMessages.length,
      itemBuilder: (context, i) {
        final m = session.communityMessages[i];
        final flag = m.corridor == Corridor.nigeria ? 'NG' : 'UK';
        final chatColors = GudGideChatColors.of(context);
        final scheme = Theme.of(context).colorScheme;
        final agency = m.companion == GuideCompanion.agency;
        final bubbleColor = m.fromAi
            ? chatColors.bubbleFor(agency: agency)
            : chatColors.userBubble;
        final onBubble = m.fromAi
            ? chatColors.onBubbleFor(agency: agency)
            : chatColors.onUserBubble;
        final isAi = m.fromAi;
        final body = isAi
            ? AiMessageText(m.text, color: onBubble)
            : Text(
                m.text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: onBubble),
              );
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.fromAi && m.companion != null) ...[
                BotAvatar(
                  shape: CompanionRouter.shapeFor(m.companion!),
                  size: 28,
                  animate: false,
                  mood: BotSentiment.fromText(m.text),
                  trackGaze: false,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: isAi
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${m.author} · $flag',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: isAi
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: bubbleColor,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isAi ? 6 : 18),
                            bottomRight: Radius.circular(isAi ? 18 : 6),
                          ),
                          border: Border.all(
                            color: scheme.outline.withValues(
                              alpha: isAi ? 0.2 : 0.12,
                            ),
                          ),
                        ),
                        child: GudGideTheme.surfaceAware(
                          context: context,
                          fill: bubbleColor,
                          child: body,
                        ),
                      ),
                    ),
                    if (isAi && m.appActions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      AppActionChips(
                        actions: m.appActions,
                        color: scheme.onSurface,
                      ),
                    ],
                    if (isAi)
                      TextButton.icon(
                        onPressed: () => _openAiReport(m.text),
                        icon: const AppIcon(GudgideIcon.flag, size: 16),
                        label: const Text('Report this reply'),
                      ),
                  ],
                ),
              ),
              if (!m.fromAi) ...[
                const SizedBox(width: 8),
                ProfilePhotoAvatar(
                  photoUrl: session.profile.profilePhotoUrl,
                  photoBytes: session.profilePhotoBytes,
                  radius: 14,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RoomBubble extends StatelessWidget {
  const _RoomBubble({
    required this.message,
    required this.isMine,
    required this.onReactHelpful,
    required this.onReactVerified,
    this.viewerIsStaff = false,
    this.helpfulCount,
    this.verifiedCount,
    this.helpfulGiven = false,
    this.verifiedGiven = false,
    this.sessionPhotoUrl = '',
    this.sessionPhotoBytes,
    this.liveAuthorPhotoUrl = '',
    this.onOpenCard,
    this.onReport,
    this.onReply,
    this.onOpenThread,
    this.onReportReply,
  });

  final RoomMessage message;
  final bool isMine;

  /// Session has staff / superAdmin — own unstamped sends stay on the team lane.
  final bool viewerIsStaff;
  final String sessionPhotoUrl;
  final Uint8List? sessionPhotoBytes;

  /// Current public-profile photo for another member (empty until fetched).
  final String liveAuthorPhotoUrl;
  final VoidCallback onReactHelpful;
  final VoidCallback onReactVerified;

  /// Counts to show when they differ from the stored ones (own tap pending).
  final int? helpfulCount;
  final int? verifiedCount;

  /// This member already gave the reaction; the button shows as selected.
  final bool helpfulGiven;
  final bool verifiedGiven;
  final VoidCallback? onOpenCard;

  /// Null for the member's own, AI and system messages.
  final VoidCallback? onReport;

  /// Starts a direct reply; null on own, AI and system messages or read-only rooms.
  final VoidCallback? onReply;

  /// Opens the one-level thread sheet for this root.
  final VoidCallback? onOpenThread;

  /// Flags an AI guide reply for the team; null on member and system messages.
  final VoidCallback? onReportReply;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chatColors = GudGideChatColors.of(context);
    final tag = message.nametag;
    final isAi = message.fromAi || message.isSystem;
    // Why: AI + staff/superAdmin share the left/team lane; members stay right.
    final isTeamLane = roomMessageIsTeamLane(
      message,
      isMine: isMine,
      viewerIsStaff: viewerIsStaff,
    );
    final alignRight = !isTeamLane;
    final mine = isMine && !isTeamLane;
    final name = tag?.displayName ?? (isAi ? 'gudgide AI' : 'Member');
    // Why: level / badge / trust stay on the Progress Card (avatar tap) —
    // the thread only shows name + photo so bubbles stay scannable.

    // Why: soft-risk sends that passed the red caution gate stay visibly red
    // for the author and peers so the acknowledgment is not silent.
    final cautionMarked = message.isCautionMarked;
    final bubbleColor = cautionMarked
        ? scheme.errorContainer
        : isAi
        ? chatColors.aiBubble
        : mine
        ? chatColors.userBubble
        : scheme.surfaceContainerLowest;
    final onBubble = cautionMarked
        ? scheme.onErrorContainer
        : isAi
        ? chatColors.onAiBubble
        : mine
        ? chatColors.onUserBubble
        : scheme.onSurface;

    // Why: own staff sends use the live session photo even on the team lane
    // (mine is false there so the bubble colour stays non-member).
    final useSessionPhoto = isMine && !isAi;
    final avatarUrl = useSessionPhoto
        ? (ProfilePhotoAvatar.httpUrl(sessionPhotoUrl) ?? tag?.photoUrl ?? '')
        : (ProfilePhotoAvatar.httpUrl(liveAuthorPhotoUrl) ??
            tag?.photoUrl ??
            '');
    final avatarBytes = useSessionPhoto ? sessionPhotoBytes : null;

    final avatar = InkWell(
      onTap: onOpenCard,
      customBorder: const CircleBorder(),
      child: isAi
          ? BotAvatar(
              shape: BotShape.circle,
              size: 32,
              animate: false,
              mood: BotSentiment.fromText(message.text),
              trackGaze: false,
            )
          : ProfilePhotoAvatar(
              photoUrl: avatarUrl,
              photoBytes: avatarBytes,
              radius: 16,
            ),
    );

    final maxBubble = MediaQuery.sizeOf(context).width * 0.78;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: alignRight
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!alignRight) ...[avatar, const SizedBox(width: 8)],
          Flexible(
            child: Column(
              crossAxisAlignment: alignRight
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      if (message.isDiasporaBrief)
                        TextSpan(
                          text: ' · Brief',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      if (message.isMilestone)
                        TextSpan(
                          text: ' · Milestone',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: GudGideColors.goldBright,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      if (message.fromStaff && !isAi)
                        TextSpan(
                          text: ' · Staff',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      if (message.priority)
                        TextSpan(
                          text: ' · priority',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: GudGideColors.goldBright),
                        ),
                      if (cautionMarked)
                        TextSpan(
                          text: ' · caution',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.error,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                    ],
                  ),
                  textAlign: alignRight ? TextAlign.right : TextAlign.left,
                ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxBubble),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: bubbleColor,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(alignRight ? 18 : 6),
                        bottomRight: Radius.circular(alignRight ? 6 : 18),
                      ),
                      border: Border.all(
                        color: cautionMarked
                            ? scheme.error.withValues(alpha: 0.65)
                            : message.isMilestone
                                ? GudGideColors.goldBright.withValues(
                                    alpha: 0.55,
                                  )
                                : scheme.outlineVariant.withValues(alpha: 0.45),
                        width: cautionMarked || message.isMilestone ? 1.5 : 1,
                      ),
                    ),
                    // Why: white customer fills under dark ambient inherit cream
                    // Theme tokens for nested chrome; re-pair to light onSurface.
                    child: GudGideTheme.surfaceAware(
                      context: context,
                      fill: bubbleColor,
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.isDiasporaBrief) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: onBubble.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Brief',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: onBubble,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (message.isMilestone) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: GudGideColors.goldBright.withValues(
                                alpha: 0.18,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              message.contentId != null &&
                                      message.contentId!.isNotEmpty
                                  ? 'Stage win · ${message.contentId}'
                                  : 'Stage win',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: onBubble,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (message.replyTo != null) ...[
                          _ReplyQuote(reply: message.replyTo!, color: onBubble),
                          const SizedBox(height: 8),
                        ],
                        if (message.media.isNotEmpty) ...[
                          ChatMessageMedia(
                            media: message.media,
                            maxWidth: maxBubble - 28,
                          ),
                          if (message.text.trim().isNotEmpty)
                            const SizedBox(height: 8),
                        ],
                        if (message.text.trim().isNotEmpty)
                          if (isAi)
                            AiMessageText(message.text, color: onBubble)
                          else
                            Text(
                              message.text,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: onBubble),
                            ),
                        if (isAi && message.citations.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          AiResourceSteps(
                            messageId: message.id,
                            citations: message.citations,
                            color: onBubble,
                          ),
                        ],
                        if (isAi && message.appActions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          AppActionChips(
                            actions: message.appActions,
                            color: onBubble,
                          ),
                        ],
                      ],
                    ),
                    ),
                  ),
                ),
                if (message.aiNote != null && message.aiNote!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    message.aiNote!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (onReportReply != null ||
                    (message.isDiasporaBrief && onReply != null))
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (message.isDiasporaBrief && onReply != null)
                          TextButton.icon(
                            onPressed: onReply,
                            icon: const AppIcon(GudgideIcon.reply, size: 16),
                            label: const Text('Reply'),
                          ),
                        if (onReportReply != null)
                          TextButton.icon(
                            onPressed: onReportReply,
                            icon: const AppIcon(GudgideIcon.flag, size: 16),
                            label: const Text('Report this reply'),
                          ),
                      ],
                    ),
                  ),
                if (!isAi && onOpenThread != null) ...[
                  const SizedBox(height: 2),
                  Align(
                    alignment: alignRight
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: TextButton(
                      onPressed: onOpenThread,
                      child: Text(
                        message.replyCount > 0
                            ? '${message.replyCount} ${message.replyCount == 1 ? 'reply' : 'replies'} · Open thread'
                            : message.isMilestone
                                ? 'Open thread'
                                : 'Start thread',
                      ),
                    ),
                  ),
                ],
                if (!isAi && !isMine) ...[
                  const SizedBox(height: 4),
                  // Why: one row always — compact buttons, and scaleDown shrinks
                  // the row on very narrow phones instead of wrapping to a
                  // second line. Match the bubble lane (staff/team stays left).
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: alignRight
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onReply != null)
                          _BubbleAction(
                            onPressed: onReply,
                            icon: const AppIcon(GudgideIcon.reply, size: 16),
                            label: 'Reply',
                          ),
                        _BubbleAction(
                          onPressed: onReactHelpful,
                          icon: const AppIcon(GudgideIcon.thumbUp, size: 16),
                          label: 'Helpful ${helpfulCount ?? message.helpfulCount}',
                          selected: helpfulGiven,
                        ),
                        _BubbleAction(
                          onPressed: onReactVerified,
                          icon: const AppIcon(GudgideIcon.verified, size: 16),
                          label:
                              'Verified ${verifiedCount ?? message.verifiedCount}',
                          selected: verifiedGiven,
                        ),
                        if (onReport != null)
                          _BubbleAction(
                            onPressed: onReport,
                            icon: const AppIcon(GudgideIcon.flag, size: 16),
                            label: 'Report',
                          ),
                      ],
                    ),
                  ),
                ] else if (!isAi &&
                    (message.helpfulCount > 0 ||
                        message.verifiedCount > 0)) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Helpful ${message.helpfulCount} · Verified ${message.verifiedCount}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
          if (alignRight) ...[const SizedBox(width: 8), avatar],
        ],
      ),
    );
  }
}

/// Compact text button for the action row under a member bubble.
class _BubbleAction extends StatelessWidget {
  const _BubbleAction({
    required this.onPressed,
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final VoidCallback? onPressed;
  final Widget icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label, maxLines: 1, softWrap: false),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        iconSize: 16,
        textStyle: Theme.of(context).textTheme.labelLarge,
        backgroundColor: selected
            ? scheme.primary.withValues(alpha: 0.12)
            : null,
      ),
    );
  }
}

/// Quote of the replied-to message shown at the top of a reply bubble.
class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({required this.reply, required this.color});

  final ReplyRef reply;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reply.authorName,
            style: theme.labelMedium?.copyWith(color: color),
          ),
          Text(
            reply.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.bodySmall?.copyWith(
              color: color.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Replying to …" strip above the composer with a cancel button.
class _ReplyPreviewBar extends StatelessWidget {
  const _ReplyPreviewBar({required this.target, required this.onCancel});

  final RoomMessage target;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final quote = ReplyRef.fromMessage(target);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Replying to ${quote.authorName}',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: scheme.primary),
                    ),
                    Text(
                      quote.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Cancel reply',
                onPressed: onCancel,
                icon: const AppIcon(GudgideIcon.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chips above the composer for the `@name` / `#topic` being typed.
class _ComposerSuggestionBar extends StatelessWidget {
  const _ComposerSuggestionBar({
    required this.trigger,
    required this.suggestions,
    required this.onPick,
  });

  final ComposerTrigger trigger;
  final List<String> suggestions;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => ActionChip(
          visualDensity: VisualDensity.compact,
          label: Text('${trigger.symbol}${suggestions[i]}'),
          onPressed: () => onPick(suggestions[i]),
        ),
      ),
    );
  }
}

/// Shown in place of a community room for Free members (open/post are Plus).
class _PlusRoomNotice extends StatelessWidget {
  const _PlusRoomNotice({required this.onUpgrade, required this.room});

  final VoidCallback onUpgrade;
  final ChatRoomInfo room;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = room.isLounge
        ? 'Community Lounge is part of gudgide Plus'
        : 'Journey chat rooms are part of gudgide Plus';
    final body = room.isLounge
        ? 'You can see Lounge activity here. Subscribe to open and post. Private AI stays free.'
        : 'You can see Journey activity here. Subscribe to open and post. Private AI stays free.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onUpgrade, child: const Text('See Plus')),
          ],
        ),
      ),
    );
  }
}

/// Compact red pill for per-room (and header) unread counts.
class _ChatUnreadPill extends StatelessWidget {
  const _ChatUnreadPill({required this.count, this.compact = false});

  final int count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final label = formatChatUnreadLabel(count);
    final scheme = Theme.of(context).colorScheme;
    final minSize = compact ? 18.0 : 22.0;
    final fontSize = compact ? 10.0 : 11.0;
    return Semantics(
      label: count == 1 ? '1 unread message' : '$count unread messages',
      child: Container(
        constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
        padding: EdgeInsets.symmetric(horizontal: label.length > 1 ? 6 : 0),
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: scheme.error.withValues(alpha: 0.28),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: scheme.onError,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            height: 1,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}

/// Tappable room title → expands Lounge + Journey list inside the same section.
///
/// Why: a separate elevated panel under the title read as a second section.
/// Open/close grows one Material (header + list). That paint sits over the
/// transcript so the chat column is not pushed down.
class _RoomPickerBar extends StatefulWidget {
  const _RoomPickerBar({
    required this.rooms,
    required this.selectedId,
    required this.userStage,
    required this.isPlus,
    required this.homeRoomId,
    required this.unreadByRoom,
    required this.onSelect,
    required this.leading,
    this.trailing = const <Widget>[],
  });

  final List<ChatRoomInfo> rooms;
  final String? selectedId;
  final int userStage;
  final bool isPlus;

  /// Soft-default when [selectedId] is not yet resolved (Journey pin home).
  final String homeRoomId;
  final Map<String, int> unreadByRoom;
  final ValueChanged<String> onSelect;

  /// Companion avatar — lives inside the edge-to-edge trigger.
  final Widget leading;

  /// Feedback (and optional actions) — same wide header, not outside the picker.
  final List<Widget> trailing;

  @override
  State<_RoomPickerBar> createState() => _RoomPickerBarState();
}

class _RoomPickerBarState extends State<_RoomPickerBar> {
  static const _expandDuration = Duration(milliseconds: 220);

  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  bool _open = false;

  /// Portal stays up while [AnimatedSize] finishes retracting.
  bool _portalVisible = false;
  double _triggerWidth = 280;
  int _closeEpoch = 0;

  bool get _privateAiSelected => isPrivateAiRoomId(widget.selectedId);

  ChatRoomInfo? get _selected {
    if (_privateAiSelected) return null;
    final want = widget.selectedId ?? widget.homeRoomId;
    for (final r in widget.rooms) {
      if (r.id == want) return r;
    }
    for (final r in widget.rooms) {
      if (r.id == widget.homeRoomId) return r;
    }
    return null;
  }

  int _unreadFor(String roomId) => widget.unreadByRoom[roomId] ?? 0;

  int get _headerUnreadTotal {
    var total = 0;
    for (final count in widget.unreadByRoom.values) {
      total += count;
    }
    return total > 99 ? 99 : total;
  }

  void _toggle() {
    if (widget.rooms.isEmpty) return;
    if (_open) {
      _close();
      return;
    }
    _closeEpoch++;
    // Why: mount the overlay collapsed, then expand next frame so AnimatedSize
    // grows within the same section instead of popping open at full height.
    setState(() {
      _open = false;
      _portalVisible = true;
    });
    _portal.show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_portalVisible) return;
      setState(() => _open = true);
    });
  }

  void _close() {
    if (!_open && !_portalVisible) return;
    final epoch = ++_closeEpoch;
    setState(() => _open = false);
    Future<void>.delayed(_expandDuration, () {
      if (!mounted || epoch != _closeEpoch || _open) return;
      _portal.hide();
      setState(() => _portalVisible = false);
    });
  }

  void _pick(String id) {
    _close();
    widget.onSelect(id);
  }

  String? _roomSubtitle(ChatRoomInfo r) {
    // Why: Lounge title + General badge are enough — no General chat line.
    if (r.isLounge) return null;
    if (r.educationOnly) {
      return 'Stages ${r.stageMin}–${r.stageMax} · education only';
    }
    return 'Stages ${r.stageMin}–${r.stageMax}';
  }

  /// Picker badge for a room — Lounge uses General instead of Home.
  String _pickerAccessBadge(ChatRoomInfo r) {
    final access = roomAccessForStage(
      userStage: widget.userStage,
      room: r,
      isPlus: widget.isPlus,
    );
    if (r.isLounge && access == RoomAccess.home) return 'General';
    return roomAccessBadge(access);
  }

  Widget _roomTile(
    BuildContext context,
    ChatRoomInfo r, {
    bool showUnread = true,
  }) {
    final selectedId = widget.selectedId ?? widget.homeRoomId;
    final selected = !_privateAiSelected && r.id == selectedId;
    final subtitle = _roomSubtitle(r);
    final unread = _unreadFor(r.id);
    final access = _pickerAccessBadge(r);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.45)
          : Colors.transparent,
      child: InkWell(
        onTap: () => _pick(r.id),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                          ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    access,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (showUnread && unread > 0) ...[
                    const SizedBox(height: 6),
                    _ChatUnreadPill(count: unread, compact: true),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _journeyRoomCard(BuildContext context, ChatRoomInfo r) {
    final selectedId = widget.selectedId ?? widget.homeRoomId;
    final selected = !_privateAiSelected && r.id == selectedId;
    final unread = _unreadFor(r.id);
    final access = _pickerAccessBadge(r);
    final subtitle = _roomSubtitle(r);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.35)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(r.id),
        borderRadius: BorderRadius.circular(16),
        child: AppSectionCard(
          // Why: room titles are tappable links — gold like Private AI.
          title: r.title,
          titleColor: scheme.primary,
          bottomPadding: 10,
          trailing: Padding(
            padding: const EdgeInsets.only(right: 8, top: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unread > 0) ...[
                  _ChatUnreadPill(count: unread, compact: true),
                  const SizedBox(width: 8),
                ],
                Text(
                  access,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          child: subtitle == null
              ? const SizedBox.shrink()
              : Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
        ),
      ),
    );
  }

  Widget _expandedList(BuildContext context) {
    final loungeRooms = widget.rooms.where((r) => r.isLounge).toList();
    final journeyRooms = widget.rooms.where((r) => r.isJourney).toList();
    // Why: use most of the free viewport so section cards fit; leave a band
    // for composer / nav (~160) and safe insets instead of a 360px cap.
    final media = MediaQuery.of(context);
    final maxHeight = (media.size.height -
            media.padding.top -
            media.padding.bottom -
            160)
        .clamp(240.0, media.size.height * 0.78);
    final scheme = Theme.of(context).colorScheme;
    final privateSelected = _privateAiSelected;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        shrinkWrap: true,
        children: [
          // Why: gold/primary link color for Private AI; Free replaces Private.
          Material(
            color: privateSelected
                ? scheme.primaryContainer.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _pick(kPrivateAiChatId),
              borderRadius: BorderRadius.circular(16),
              child: AppSectionCard(
                title: 'Private AI',
                titleColor: scheme.primary,
                bottomPadding: 10,
                trailing: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 2),
                  child: Text(
                    'Free',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                child: const SizedBox.shrink(),
              ),
            ),
          ),
          // Why: Lounge above Journey; open list uses per-room pills only —
          // section totals duplicated the same count (esp. single Lounge room).
          // Closed header still shows the aggregate (`_headerUnreadTotal`).
          if (loungeRooms.isNotEmpty)
            AppSectionCard(
              bottomPadding: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final r in loungeRooms) _roomTile(context, r),
                ],
              ),
            ),
          if (journeyRooms.isNotEmpty) ...[
            // Why: Journey Stages pattern — section title on page background.
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.isPlus ? 'Journey rooms' : 'Journey rooms · Plus',
                // Why: muted chrome like Profile section labels — not gold.
                style: GudGideChromeText.sectionTitle(context),
              ),
            ),
            for (final r in journeyRooms) _journeyRoomCard(context, r),
          ],
        ],
      ),
    );
  }

  Widget _headerRow(BuildContext context, {required bool interactive}) {
    final selected = _selected;
    final headerUnread = _headerUnreadTotal;
    final scheme = Theme.of(context).colorScheme;
    // Why: closed trigger shows only the selected chat name — no extra
    // subtitle headers that fight the AppSectionCard titles when open.
    final title = _privateAiSelected
        ? 'Private AI'
        : (selected?.title ?? 'Select a room');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          widget.leading,
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: interactive && widget.rooms.isNotEmpty ? _toggle : null,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (!_open && headerUnread > 0) ...[
                        _ChatUnreadPill(count: headerUnread, compact: true),
                        const SizedBox(width: 8),
                      ],
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: AppIcon(
                          GudgideIcon.expand,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ...widget.trailing,
        ],
      ),
    );
  }

  /// Edge-to-edge shell: header (avatar · title · Feedback) + expanding cards.
  ///
  /// [expand] false keeps header-only height for the invisible in-flow placeholder
  /// while the overlay copy grows over the chat.
  Widget _sectionShell(
    BuildContext context, {
    required bool interactive,
    required bool expand,
    bool elevated = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    // Why: Profile paints AppSectionCards (surfaceContainerLowest / white) on
    // scaffoldBackgroundColor (accentSoft cream). Open picker must use that
    // same page fill — scheme.surface is also white, so cards vanished.
    final pageBg = Theme.of(context).scaffoldBackgroundColor;
    final cardBg = scheme.surfaceContainerLowest;
    return Material(
      color: expand ? pageBg : cardBg,
      shape: RoundedRectangleBorder(
        // Why: flush with the Chat column (edge-to-edge); soft bottom corners
        // when open so the overlay does not look like a floating inset card.
        borderRadius: expand
            ? const BorderRadius.vertical(bottom: Radius.circular(16))
            : BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      elevation: elevated ? 6 : 0,
      shadowColor: Colors.black38,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: cardBg,
            child: _headerRow(context, interactive: interactive),
          ),
          AnimatedSize(
            duration: _expandDuration,
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: expand ? _expandedList(context) : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _triggerWidth = constraints.maxWidth;
        // Why: when open, the real expanding section paints in the overlay at
        // the same origin as this target; the in-flow copy stays header-sized
        // (and invisible) so the chat column does not jump.
        final inFlow = _sectionShell(
          context,
          interactive: !_portalVisible,
          expand: false,
        );
        return OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) {
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    // Why: light dismiss without a heavy modal sheet look.
                    child: const ColoredBox(color: Color(0x22000000)),
                  ),
                ),
                CompositedTransformFollower(
                  link: _link,
                  showWhenUnlinked: false,
                  targetAnchor: Alignment.topLeft,
                  followerAnchor: Alignment.topLeft,
                  offset: Offset.zero,
                  child: SizedBox(
                    width: _triggerWidth,
                    child: _sectionShell(
                      context,
                      interactive: true,
                      expand: _open,
                      elevated: true,
                    ),
                  ),
                ),
              ],
            );
          },
          child: CompositedTransformTarget(
            link: _link,
            child: _portalVisible
                ? IgnorePointer(
                    child: Opacity(opacity: 0, child: inFlow),
                  )
                : inFlow,
          ),
        );
      },
    );
  }
}
