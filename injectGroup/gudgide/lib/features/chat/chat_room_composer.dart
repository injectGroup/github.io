import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/features/chat/tag_search_sheet.dart';
import 'package:gudgide/services/chat_media_upload.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:image_picker/image_picker.dart';

/// Payload from [ChatRoomComposer] when the member taps Send.
class ChatRoomComposerSend {
  const ChatRoomComposerSend({
    required this.text,
    this.media = const [],
  });

  final String text;
  final List<ChatMediaItem> media;
}

/// Shared room composer: optional @/# tagging, image attach, send.
///
/// Used by Member Private AI, thread sheets, and any surface that should match
/// Lounge chat affordances without forking mention logic.
class ChatRoomComposer extends StatefulWidget {
  const ChatRoomComposer({
    super.key,
    required this.roomId,
    required this.onSend,
    this.controller,
    this.focusNode,
    this.enabled = true,
    this.busy = false,
    this.hintText = 'Message, @ to tag',
    this.enableMentions = true,
    this.enableTopics = false,
    this.enableMedia = true,
    this.memberHandles = const [],
    this.topicTags = const [],
    this.maxLength = 2000,
  });

  final String? roomId;
  final Future<void> Function(ChatRoomComposerSend draft) onSend;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool enabled;
  final bool busy;
  final String hintText;
  final bool enableMentions;
  final bool enableTopics;
  final bool enableMedia;
  final List<String> memberHandles;
  final List<String> topicTags;
  final int maxLength;

  @override
  State<ChatRoomComposer> createState() => _ChatRoomComposerState();
}

class _ChatRoomComposerState extends State<ChatRoomComposer> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  var _ownsFocus = false;
  ComposerTrigger? _tagBrowse;
  ChatMediaItem? _pendingMedia;
  var _attachBusy = false;
  var _sending = false;

  bool get _canTag =>
      widget.enabled && (widget.enableMentions || widget.enableTopics);

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      // Owned locally when the parent did not pass a controller.
    }
    _ownsFocus = widget.focusNode == null;
    _controller.addListener(_onText);
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    if (widget.controller == null) {
      _controller.dispose();
    }
    if (_ownsFocus) {
      _focus.dispose();
    }
    super.dispose();
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  ComposerToken? get _activeToken {
    if (!_canTag) return null;
    final cursor = _controller.selection.baseOffset >= 0
        ? _controller.selection.baseOffset
        : _controller.text.length;
    final token = activeComposerToken(_controller.text, cursor);
    if (token == null) return null;
    if (token.trigger == ComposerTrigger.mention && !widget.enableMentions) {
      return null;
    }
    if (token.trigger == ComposerTrigger.topic && !widget.enableTopics) {
      return null;
    }
    return token;
  }

  List<String> get _suggestions {
    final token = _activeToken;
    if (token == null) return const [];
    return composerSuggestions(
      token,
      memberHandles: widget.memberHandles,
      topicTags: widget.topicTags,
    );
  }

  void _applySuggestion(ComposerToken token, String value) {
    final applied = applyComposerSuggestion(_controller.text, token, value);
    _controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
    );
    _focus.requestFocus();
  }

  void _openTagSearch(ComposerTrigger trigger) {
    setState(() => _tagBrowse = trigger);
    _focus.requestFocus();
  }

  void _applyTagPick(ComposerTrigger trigger, String value) {
    final cursor = _controller.selection.baseOffset >= 0
        ? _controller.selection.baseOffset
        : _controller.text.length;
    final applied = insertComposerTag(
      _controller.text,
      cursor,
      trigger,
      value,
    );
    _controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
    );
    setState(() => _tagBrowse = null);
    _focus.requestFocus();
  }

  Future<void> _attach() async {
    final roomId = widget.roomId;
    if (!widget.enableMedia ||
        !widget.enabled ||
        _attachBusy ||
        widget.busy ||
        roomId == null) {
      return;
    }
    setState(() => _attachBusy = true);
    try {
      final item = await ChatMediaUpload().pickAndUpload(
        roomId: roomId,
        source: ImageSource.gallery,
      );
      if (!mounted) return;
      setState(() {
        _attachBusy = false;
        if (item != null) _pendingMedia = item;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _attachBusy = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not attach: $e')),
      );
    }
  }

  bool get _canSend {
    if (!widget.enabled || widget.busy || _sending || _attachBusy) return false;
    final hasText = _controller.text.trim().isNotEmpty;
    final hasMedia = _pendingMedia != null;
    return hasText || hasMedia;
  }

  Future<void> _send() async {
    if (!_canSend) return;
    final draft = ChatRoomComposerSend(
      text: _controller.text.trim(),
      media: _pendingMedia == null ? const [] : [_pendingMedia!],
    );
    setState(() => _sending = true);
    try {
      await widget.onSend(draft);
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _pendingMedia = null;
        _tagBrowse = null;
        _sending = false;
      });
    } catch (_) {
      if (mounted) setState(() => _sending = false);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = _activeToken;
    final suggestions = _suggestions;
    final showTopics = widget.enableTopics;
    final showMentions = widget.enableMentions;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_tagBrowse != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: TagSearchPanel(
              trigger: _tagBrowse!,
              memberHandles: widget.memberHandles,
              topicTags: widget.topicTags,
              onCancel: () => setState(() => _tagBrowse = null),
              onPick: (value) => _applyTagPick(_tagBrowse!, value),
            ),
          ),
        if (token != null && suggestions.isNotEmpty)
          _ComposerSuggestionBar(
            trigger: token.trigger,
            suggestions: suggestions,
            onPick: (value) => _applySuggestion(token, value),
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
                  onPressed: widget.busy
                      ? null
                      : () => setState(() => _pendingMedia = null),
                  icon: const AppIcon(GudgideIcon.close, size: 20),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            0,
            12,
            keyboardAwareGap(context, resting: 12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (widget.enableMedia)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: IconButton(
                    tooltip: _attachBusy ? 'Uploading…' : 'Attach photo',
                    onPressed: widget.enabled &&
                            !_attachBusy &&
                            !widget.busy &&
                            widget.roomId != null
                        ? () => unawaited(_attach())
                        : null,
                    icon: _attachBusy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AppIcon(GudgideIcon.attachment, size: 22),
                  ),
                ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  enabled: widget.enabled && !widget.busy,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: widget.maxLength,
                  buildCounter: nearLimitCounter,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => unawaited(_send()),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _canTag
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (showMentions)
                                IconButton(
                                  tooltip: 'Search members to @tag',
                                  onPressed: () =>
                                      _openTagSearch(ComposerTrigger.mention),
                                  icon: const Text('@'),
                                ),
                              if (showTopics)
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
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: ChatSendButton(
                  busy: widget.busy || _sending,
                  onPressed: _canSend ? () => unawaited(_send()) : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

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
