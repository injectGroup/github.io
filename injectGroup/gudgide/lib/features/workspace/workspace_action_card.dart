import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/rag_client.dart';

/// Confirm / dismiss AI-proposed Workspace calendar or note changes.
class WorkspaceActionCard extends StatefulWidget {
  const WorkspaceActionCard({
    super.key,
    required this.actions,
    this.onChanged,
  });

  final List<WorkspaceAiAction> actions;
  final VoidCallback? onChanged;

  @override
  State<WorkspaceActionCard> createState() => _WorkspaceActionCardState();
}

class _WorkspaceActionCardState extends State<WorkspaceActionCard> {
  final _busy = <String>{};
  late List<WorkspaceAiAction> _actions;

  @override
  void initState() {
    super.initState();
    _actions = List<WorkspaceAiAction>.from(widget.actions);
  }

  @override
  void didUpdateWidget(covariant WorkspaceActionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actions != widget.actions) {
      _actions = List<WorkspaceAiAction>.from(widget.actions);
    }
  }

  Future<void> _apply(WorkspaceAiAction action, {required bool discard}) async {
    final id = action.actionId;
    if (id == null || id.isEmpty) return;
    setState(() => _busy.add(id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('applyWorkspaceAction');
      await callable.call(<String, dynamic>{
        'actionId': id,
        'discard': discard,
      });
      if (!mounted) return;
      setState(() {
        _actions.removeWhere((a) => a.actionId == id);
        _busy.remove(id);
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            discard
                ? 'Workspace change dismissed.'
                : 'Workspace updated: ${action.summary ?? action.op ?? 'done'}',
          ),
        ),
      );
      widget.onChanged?.call();
    } catch (e) {
      debugPrint('workspace_action_apply: $e');
      if (!mounted) return;
      setState(() => _busy.remove(id));
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update Workspace. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _actions
        .where((a) => a.needsConfirmation && (a.actionId?.isNotEmpty ?? false))
        .toList();
    final applied = _actions.where((a) => a.applied).toList();
    if (pending.isEmpty && applied.isEmpty) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);

    Widget wrapMotion(Widget child, int i) {
      if (reduce) return child;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 280 + i * 40),
        curve: Curves.easeOutCubic,
        builder: (context, t, c) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 8),
            child: c,
          ),
        ),
        child: child,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...applied.asMap().entries.map(
            (e) => wrapMotion(
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: GudGideColors.tertiaryContainerLight.withValues(
                    alpha: 0.7,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.check_circle_rounded,
                      color: scheme.tertiary,
                    ),
                    title: Text(e.value.summary ?? 'Workspace updated'),
                    subtitle: Text(e.value.op ?? 'applied'),
                  ),
                ),
              ),
              e.key,
            ),
          ),
          ...pending.asMap().entries.map((entry) {
            final a = entry.value;
            final id = a.actionId!;
            final busy = _busy.contains(id);
            return wrapMotion(
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: scheme.secondaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.edit_calendar_outlined,
                              color: scheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Workspace permission',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          a.summary ?? 'Apply this Workspace change?',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (a.op != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              a.op!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: busy
                                  ? null
                                  : () => _apply(a, discard: false),
                              child: Text(busy ? 'Saving…' : 'Confirm'),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => _apply(a, discard: true),
                              child: const Text('Dismiss'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              entry.key + applied.length,
            );
          }),
        ],
      ),
    );
  }
}
