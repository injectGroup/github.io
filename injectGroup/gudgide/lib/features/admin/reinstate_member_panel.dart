import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/moderation_flags_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// SuperAdmin lookup: clear ban / set strike count per moderation-strikes runbook.
class ReinstateMemberPanel extends StatefulWidget {
  const ReinstateMemberPanel({super.key, this.service, this.directory});

  final ModerationFlagsService? service;
  final AdminMemberDirectory? directory;

  @override
  State<ReinstateMemberPanel> createState() => _ReinstateMemberPanelState();
}

class _ReinstateMemberPanelState extends State<ReinstateMemberPanel> {
  late final ModerationFlagsService _service =
      widget.service ?? ModerationFlagsService();
  late final AdminMemberDirectory _directory =
      widget.directory ?? AdminMemberDirectory();
  final _email = TextEditingController();
  final _note = TextEditingController();
  int _strikes = 0;
  bool _busy = false;
  AdminMemberIdentity? _identity;
  Map<String, dynamic>? _preview;

  @override
  void dispose() {
    _email.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final identity = await _directory.resolve(_email.text.trim());
    if (!mounted) return;
    if (identity == null) {
      setState(() {
        _identity = null;
        _preview = null;
      });
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No member found for that email')),
      );
      return;
    }
    final data = await _service.loadUser(identity.uid);
    if (!mounted) return;
    setState(() {
      _identity = identity;
      _preview = data;
    });
  }

  Future<void> _apply() async {
    final identity = _identity ?? await _directory.resolve(_email.text.trim());
    if (identity == null || _busy) return;
    setState(() {
      _busy = true;
      _identity = identity;
    });
    final result = await _service.reinstateMember(
      userId: identity.uid,
      banStrikes: _strikes,
      note: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? '${identity.registrationId}: strikes set to $_strikes, ban cleared'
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
            'Look up a member by registration email. Super admin can clear a '
            'chat ban and set ban strikes to 0–2.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          ValidatedTextField(
            controller: _email,
            label: 'Member email',
            validator: InputValidators.email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => setState(() {
              _identity = null;
              _preview = null;
            }),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _lookup, child: const Text('Look up')),
          if (_identity != null) ...[
            const SizedBox(height: 8),
            Text(
              _identity!.listLine,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              banned
                  ? 'Banned · strikes ${strikes ?? '—'}'
                  : 'Not banned · strikes ${strikes ?? 0}',
              style: theme.textTheme.labelLarge,
            ),
          ],
          const SizedBox(height: 8),
          Text('Set ban strikes to', style: theme.textTheme.labelLarge),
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
            onPressed: _busy || _email.text.trim().isEmpty ? null : _apply,
            child: Text(_busy ? 'Saving…' : 'Reinstate / adjust strikes'),
          ),
        ],
      ),
    );
  }
}
