import 'package:flutter/material.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/services/ops_admin_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// SuperAdmin ops: grant/revoke Plus + registration email smoke test.
class OpsToolsPanel extends StatefulWidget {
  const OpsToolsPanel({super.key, this.service});

  final OpsAdminService? service;

  @override
  State<OpsToolsPanel> createState() => _OpsToolsPanelState();
}

class _OpsToolsPanelState extends State<OpsToolsPanel> {
  late final OpsAdminService _ops = widget.service ?? OpsAdminService();
  final _uid = TextEditingController();
  final _days = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _uid.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _grant(String tier) async {
    final uid = _uid.text.trim();
    if (uid.isEmpty || _busy) return;
    setState(() => _busy = true);
    final daysRaw = _days.text.trim();
    final days = daysRaw.isEmpty ? null : int.tryParse(daysRaw);
    final result = await _ops.grantPlan(
      userId: uid,
      tier: tier,
      days: tier == 'plus' ? days : null,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Plan set to $tier'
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
    return AppSectionCard(
      title: 'Ops tools',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Grant or revoke Plus until payments ship. Smoke-test the '
            'registration email path.',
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
                onPressed: _busy || _uid.text.trim().isEmpty
                    ? null
                    : () => _grant('plus'),
                child: const Text('Grant Plus'),
              ),
              OutlinedButton(
                onPressed: _busy || _uid.text.trim().isEmpty
                    ? null
                    : () => _grant('free'),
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
