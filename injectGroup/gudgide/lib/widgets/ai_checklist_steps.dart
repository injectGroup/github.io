import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/services/ai_resource_steps_store.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Tickable document / to-do checklist inside an AI bubble (no URL required).
///
/// Why: VAC bring-pack and similar guidance need checkmarks per item. Resources
/// steps are for official links; this sheet is for papers the member confirms.
class AiChecklistSteps extends StatefulWidget {
  const AiChecklistSteps({
    super.key,
    required this.messageId,
    required this.items,
    required this.color,
    this.title = 'Documents to bring — tick each',
  });

  final String messageId;
  final List<String> items;
  final Color color;
  final String title;

  @override
  State<AiChecklistSteps> createState() => _AiChecklistStepsState();
}

class _AiChecklistStepsState extends State<AiChecklistSteps> {
  final Set<String> _done = {};
  var _hydrated = false;

  @override
  void initState() {
    super.initState();
    unawaited(_hydrate());
  }

  @override
  void didUpdateWidget(covariant AiChecklistSteps oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messageId != widget.messageId) {
      _hydrated = false;
      _done.clear();
      unawaited(_hydrate());
    }
  }

  Future<void> _hydrate() async {
    final loaded = await AiResourceStepsStore.load(widget.messageId);
    if (!mounted) return;
    setState(() {
      _done.addAll(loaded);
      _hydrated = true;
    });
  }

  Future<void> _persist() => AiResourceStepsStore.save(widget.messageId, _done);

  String _keyFor(String item, int index) {
    final label = item.trim();
    if (label.isEmpty) return '${widget.messageId}-$index';
    return label;
  }

  void _toggle(String item, int index) {
    final key = _keyFor(item, index);
    setState(() {
      if (_done.contains(key)) {
        _done.remove(key);
      } else {
        _done.add(key);
      }
    });
    unawaited(_persist());
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final raw in widget.items)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final color = widget.color;
    final total = items.length;
    final doneCount = items.asMap().entries.where((e) {
      return _done.contains(_keyFor(e.value, e.key));
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
        ),
        const SizedBox(height: 2),
        Text(
          !_hydrated
              ? 'Check each item when you have it ($total).'
              : doneCount == 0
                  ? 'Check each item when you have it ($total).'
                  : 'Progress $doneCount of $total',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: color.withValues(alpha: 0.85)),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _itemRow(context, items[i], i, color),
        ],
      ],
    );
  }

  Widget _itemRow(
    BuildContext context,
    String item,
    int index,
    Color color,
  ) {
    final key = _keyFor(item, index);
    final checked = _done.contains(key);
    final step = index + 1;

    return Material(
      color: color.withValues(alpha: checked ? 0.12 : 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey<String>('ai_checklist_step_$index'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _toggle(item, index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 1),
                child: AppIcon(
                  checked ? GudgideIcon.checkCircle : GudgideIcon.radioOff,
                  filled: checked,
                  size: 22,
                  color: color,
                ),
              ),
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.7)),
                ),
                child: Text(
                  '$step',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Item $step',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: color.withValues(alpha: 0.8)),
                    ),
                    Text(
                      item,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: color,
                            decoration: checked
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            decorationColor: color.withValues(alpha: 0.65),
                            height: 1.35,
                          ),
                    ),
                    Text(
                      checked ? 'Ready — tap to undo' : 'Tap when you have this',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: color.withValues(alpha: 0.75)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
