import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Searchable list of `@` members or `#` topics.
///
/// Prefer embedding via [TagSearchPanel] under the composer trigger so Chat
/// never stacks a second modal on an open sheet.
class TagSearchPanel extends StatefulWidget {
  const TagSearchPanel({
    super.key,
    required this.trigger,
    required this.memberHandles,
    required this.topicTags,
    required this.onPick,
    this.onCancel,
    this.maxHeight,
  });

  final ComposerTrigger trigger;
  final List<String> memberHandles;
  final List<String> topicTags;
  final ValueChanged<String> onPick;
  final VoidCallback? onCancel;
  final double? maxHeight;

  @override
  State<TagSearchPanel> createState() => _TagSearchPanelState();
}

class _TagSearchPanelState extends State<TagSearchPanel> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _matches => composerSuggestions(
    ComposerToken(
      trigger: widget.trigger,
      query: _query.trim().replaceFirst(RegExp(r'^[@#]'), ''),
      start: 0,
      end: 0,
    ),
    memberHandles: widget.memberHandles,
    topicTags: widget.topicTags,
    limit: 200,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMention = widget.trigger == ComposerTrigger.mention;
    final matches = _matches;
    final maxH = widget.maxHeight ?? MediaQuery.sizeOf(context).height * 0.35;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isMention ? 'Tag a member' : 'Tag a topic',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (widget.onCancel != null)
                IconButton(
                  tooltip: 'Close',
                  onPressed: widget.onCancel,
                  icon: const AppIcon(GudgideIcon.close),
                ),
            ],
          ),
          Text(
            isMention
                ? 'Search people in this room, or tag @gudgide'
                : 'Search topics to file your message under',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              prefixIcon: const AppIcon(GudgideIcon.search),
              hintText: isMention ? 'Search @ members' : 'Search # topics',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: matches.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      isMention
                          ? 'No member matches "${_query.trim()}".'
                          : 'No topic matches "${_query.trim()}".',
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: matches.length,
                    itemBuilder: (context, i) => ListTile(
                      dense: true,
                      title: Text('${widget.trigger.symbol}${matches[i]}'),
                      onTap: () => widget.onPick(matches[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet for tag browse. Prefer [TagSearchPanel] expanded under the trigger.
class TagSearchSheet extends StatefulWidget {
  const TagSearchSheet({
    super.key,
    required this.trigger,
    required this.memberHandles,
    required this.topicTags,
  });

  final ComposerTrigger trigger;
  final List<String> memberHandles;
  final List<String> topicTags;

  /// Resolves to the picked handle/topic (without its symbol); null if closed.
  static Future<String?> open(
    BuildContext context, {
    required ComposerTrigger trigger,
    required List<String> memberHandles,
    required List<String> topicTags,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => TagSearchSheet(
        trigger: trigger,
        memberHandles: memberHandles,
        topicTags: topicTags,
      ),
    );
  }

  @override
  State<TagSearchSheet> createState() => _TagSearchSheetState();
}

class _TagSearchSheetState extends State<TagSearchSheet> {
  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: keyboardAwareGap(context) + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetHeader(
              title: widget.trigger == ComposerTrigger.mention
                  ? 'Tag a member'
                  : 'Tag a topic',
              subtitle: widget.trigger == ComposerTrigger.mention
                  ? 'Search people in this room, or tag @gudgide'
                  : 'Search topics to file your message under',
            ),
            TagSearchPanel(
              trigger: widget.trigger,
              memberHandles: widget.memberHandles,
              topicTags: widget.topicTags,
              maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              onPick: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
      ),
    );
  }
}
