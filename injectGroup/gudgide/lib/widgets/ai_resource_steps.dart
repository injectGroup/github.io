import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:url_launcher/url_launcher.dart';

/// Numbered resource checklist inside an AI bubble — open and tick one step at a time.
///
/// Why: shared by community chat and Journey companion so official links stay
/// visible wherever the guide claims a step sheet.
class AiResourceSteps extends StatefulWidget {
  const AiResourceSteps({
    super.key,
    required this.messageId,
    required this.citations,
    required this.color,
  });

  final String messageId;
  final List<Map<String, String>> citations;
  final Color color;

  @override
  State<AiResourceSteps> createState() => _AiResourceStepsState();
}

class _AiResourceStepsState extends State<AiResourceSteps> {
  /// Session-local checks keyed by citation URL (or title fallback).
  final Set<String> _done = {};

  String _keyFor(Map<String, String> c, int index) {
    final url = (c['url'] ?? '').trim();
    if (url.isEmpty) return '${widget.messageId}-$index';
    return url;
  }

  Future<void> _openStep(Map<String, String> c, int index) async {
    final url = (c['url'] ?? '').trim();
    if (url.isEmpty) return;
    await launchUrl(Uri.parse(url));
    if (!mounted) return;
    setState(() => _done.add(_keyFor(c, index)));
  }

  void _toggleCheck(Map<String, String> c, int index) {
    final key = _keyFor(c, index);
    setState(() {
      if (_done.contains(key)) {
        _done.remove(key);
      } else {
        _done.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.citations.isEmpty) return const SizedBox.shrink();
    final color = widget.color;
    final total = widget.citations.length;
    final doneCount = widget.citations.asMap().entries.where((e) {
      return _done.contains(_keyFor(e.value, e.key));
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '📚 Resources — step by step',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
        ),
        const SizedBox(height: 2),
        Text(
          doneCount == 0
              ? 'Check each link when you have reviewed it ($total steps).'
              : 'Progress $doneCount of $total',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: color.withValues(alpha: 0.85)),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < widget.citations.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _stepRow(context, widget.citations[i], i, color),
        ],
      ],
    );
  }

  Widget _stepRow(
    BuildContext context,
    Map<String, String> c,
    int index,
    Color color,
  ) {
    final key = _keyFor(c, index);
    final checked = _done.contains(key);
    final title = (c['title'] ?? 'Source').trim().isEmpty
        ? 'Source'
        : (c['title'] ?? 'Source').trim();
    final step = index + 1;

    return Material(
      color: color.withValues(alpha: checked ? 0.12 : 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openStep(c, index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _toggleCheck(c, index),
                customBorder: const CircleBorder(),
                child: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 1),
                  child: AppIcon(
                    checked ? GudgideIcon.checkCircle : GudgideIcon.radioOff,
                    filled: checked,
                    size: 22,
                    color: color,
                  ),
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
                      'Step $step',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: color.withValues(alpha: 0.8)),
                    ),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: color,
                            decoration: checked
                                ? TextDecoration.lineThrough
                                : TextDecoration.underline,
                            decorationColor: color.withValues(alpha: 0.65),
                            height: 1.35,
                          ),
                    ),
                    Text(
                      checked ? 'Reviewed — tap to open again' : 'Tap to open',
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
