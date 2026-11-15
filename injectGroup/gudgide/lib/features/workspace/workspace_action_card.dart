import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...applied.map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: scheme.tertiaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(a.summary ?? 'Workspace updated'),
                  subtitle: Text(a.op ?? 'applied'),
                ),
              ),
            ),
          ),
          ...pending.map((a) {
            final id = a.actionId!;
            final busy = _busy.contains(id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: scheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Workspace permission',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        a.summary ?? 'Apply this Workspace change?',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      if (a.op != null)
                        Text(
                          a.op!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 8),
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
                            onPressed:
                                busy ? null : () => _apply(a, discard: true),
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
