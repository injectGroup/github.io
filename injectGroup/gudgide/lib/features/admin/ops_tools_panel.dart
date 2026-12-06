import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/ops_admin_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// SuperAdmin ops: grant/revoke Plus + registration email smoke test.
class OpsToolsPanel extends StatefulWidget {
  const OpsToolsPanel({super.key, this.service, this.directory});

  final OpsAdminService? service;
  final AdminMemberDirectory? directory;

  @override
  State<OpsToolsPanel> createState() => _OpsToolsPanelState();
}

class _OpsToolsPanelState extends State<OpsToolsPanel> {
  late final OpsAdminService _ops = widget.service ?? OpsAdminService();
  late final AdminMemberDirectory _directory =
      widget.directory ?? AdminMemberDirectory();
  final _email = TextEditingController();
  final _days = TextEditingController();
  bool _busy = false;
  AdminMemberIdentity? _resolved;

  @override
  void dispose() {
    _email.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final raw = _email.text.trim();
    if (raw.isEmpty) return;
    final identity = await _directory.resolve(raw);
    if (!mounted) return;
    setState(() => _resolved = identity);
    if (identity == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No member found for that email')),
      );
    }
  }

  Future<void> _grant(String tier) async {
    final identity = _resolved ?? await _directory.resolve(_email.text.trim());
    if (identity == null || _busy) {
      if (mounted && identity == null) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Look up a member email first')),
        );
      }
      return;
    }
    setState(() {
      _busy = true;
      _resolved = identity;
    });
    final daysRaw = _days.text.trim();
    final days = daysRaw.isEmpty ? null : int.tryParse(daysRaw);
    final result = await _ops.grantPlan(
      userId: identity.uid,
      tier: tier,
      days: tier == 'plus' ? days : null,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? '${identity.registrationId} → $tier'
              : (result.message ?? 'Grant failed'),
        ),
      ),
    );
  }

  Future<void> _smoke() async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await _ops.smokeRegistrationEmail();
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Smoke email sent${result.message != null ? ' to ${result.message}' : ''}'
              : (result.message ?? 'Smoke failed'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emailOk = InputValidators.email(_email.text).isOk ||
        _email.text.trim().isNotEmpty;
    return AppSectionCard(
      title: 'Ops tools',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Grant or revoke Plus until payments ship. Look up members by '
            'registration email — never by machine ids.',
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
            onChanged: (_) => setState(() => _resolved = null),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _email.text.trim().isEmpty ? null : _lookup,
            child: const Text('Look up'),
          ),
          if (_resolved != null) ...[
            const SizedBox(height: 8),
            Text(
              '${_resolved!.displayName} · ${_resolved!.registrationId} · '
              '${_resolved!.planTier == 'plus' ? 'Plus' : 'Free'}',
              style: theme.textTheme.labelLarge,
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _days,
            decoration: const InputDecoration(
              labelText: 'Plus days (optional)',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy || !emailOk ? null : () => _grant('plus'),
                child: const Text('Grant Plus'),
              ),
              OutlinedButton(
                onPressed: _busy || !emailOk ? null : () => _grant('free'),
                child: const Text('Revoke to Free'),
              ),
              OutlinedButton(
                onPressed: _busy ? null : _smoke,
                child: const Text('Smoke registration email'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
