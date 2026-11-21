import 'package:flutter/material.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/services/moderation_flags_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// SuperAdmin lookup: clear ban / set strike count per moderation-strikes runbook.
class ReinstateMemberPanel extends StatefulWidget {
  const ReinstateMemberPanel({super.key, this.service});

  final ModerationFlagsService? service;

  @override
  State<ReinstateMemberPanel> createState() => _ReinstateMemberPanelState();
}

class _ReinstateMemberPanelState extends State<ReinstateMemberPanel> {
  late final ModerationFlagsService _service =
      widget.service ?? ModerationFlagsService();
  final _uid = TextEditingController();
  final _note = TextEditingController();
  int _strikes = 0;
  bool _busy = false;
  Map<String, dynamic>? _preview;

  @override
  void dispose() {
    _uid.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final id = _uid.text.trim();
    if (id.isEmpty) return;
    final data = await _service.loadUser(id);
    if (!mounted) return;
    setState(() => _preview = data);
  }

  Future<void> _apply() async {
    final id = _uid.text.trim();
    if (id.isEmpty || _busy) return;
    setState(() => _busy = true);
    final result = await _service.reinstateMember(
      userId: id,
      banStrikes: _strikes,
      note: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Updated strikes to $_strikes and cleared ban'
              : (result.message ?? 'Failed'),
        ),
      ),
    );
    if (result.ok) await _lookup();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final banned = _preview?['banned'] == true;
    final strikes = (_preview?['banStrikes'] as num?)?.toInt();
    return AppSectionCard(
      title: 'Strikes & reinstate',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Look up a member by uid. Super admin can clear a chat ban and set '
            'banStrikes to 0–2.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          ValidatedTextField(
            controller: _uid,
            label: 'Member uid',
            validator: (v) => v.trim().isEmpty
                ? const FieldCheck.error('Enter a member uid')
                : const FieldCheck.ok(),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _lookup, child: const Text('Look up')),
          if (_preview != null) ...[
            const SizedBox(height: 8),
            Text(
              banned
                  ? 'Banned · strikes ${strikes ?? '—'}'
                  : 'Not banned · strikes ${strikes ?? 0}',
              style: theme.textTheme.labelLarge,
            ),
          ],
          const SizedBox(height: 8),
          Text('Set banStrikes to', style: theme.textTheme.labelLarge),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('0')),
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 2, label: Text('2')),
            ],
            selected: {_strikes},
            onSelectionChanged: (s) => setState(() => _strikes = s.first),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Staff note',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy || _uid.text.trim().isEmpty ? null : _apply,
            child: Text(_busy ? 'Saving…' : 'Reinstate / adjust strikes'),
          ),
        ],
      ),
    );
  }
}
