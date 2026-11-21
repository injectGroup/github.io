import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Searchable list of `@` members or `#` topics, opened from the composer.
///
/// Why: the strip above the composer only shows a handful of chips while
/// typing; members also want to browse and search the whole list.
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
      showDragHandle: true,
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: keyboardAwareGap(context) + bottomInset,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeader(
                title: isMention ? 'Tag a member' : 'Tag a topic',
                subtitle: isMention
                    ? 'Search people in this room, or tag @gudgide'
                    : 'Search topics to file your message under',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    prefixIcon: const AppIcon(GudgideIcon.search),
                    hintText: isMention
                        ? 'Search @ members'
                        : 'Search # topics',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              Flexible(
                child: matches.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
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
                          title: Text('${widget.trigger.symbol}${matches[i]}'),
                          onTap: () => Navigator.of(context).pop(matches[i]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
