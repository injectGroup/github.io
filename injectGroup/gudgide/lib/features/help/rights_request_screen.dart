import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/rights_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

const _types = <({String id, String label})>[
  (id: 'access', label: 'Access — give me a copy of my data'),
  (id: 'portability', label: 'Portability — machine-readable export'),
  (id: 'rectification', label: 'Correction — fix inaccurate data'),
  (id: 'erasure', label: 'Erasure — delete my personal data'),
  (id: 'restriction', label: 'Restriction — limit how you use my data'),
  (id: 'objection', label: 'Objection — stop marketing / AI where allowed'),
  (
    id: 'automated_review',
    label: 'Review — human look at a strike, restriction, or ban',
  ),
  (id: 'complaint', label: 'Complaint — record a data-protection complaint'),
];

/// Member form to open an accountRightsRequests case.
class RightsRequestScreen extends StatefulWidget {
  const RightsRequestScreen({super.key, required this.session});

  final SessionState session;

  static Future<void> open(BuildContext context, SessionState session) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RightsRequestScreen(session: session),
      ),
    );
  }

  @override
  State<RightsRequestScreen> createState() => _RightsRequestScreenState();
}

class _RightsRequestScreenState extends State<RightsRequestScreen> {
  final _service = RightsService();
  final _detail = TextEditingController();
  String _type = 'access';
  bool _secondary = false;
  bool _busy = false;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final result = await _service.createRequest(
      type: _type,
      detail: _detail.text,
      secondaryConfirm: _secondary,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Request ${result.requestId} opened. Due ${result.message ?? "within one month"}.'
              : (result.message ?? 'Could not open request'),
        ),
      ),
    );
    if (result.ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rights request')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AppSectionCard(
            title: 'What do you need?',
            child: Column(
              children: [
                for (final t in _types)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.label),
                    value: t.id,
                    groupValue: _type,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _type = v ?? _type),
                  ),
                TextField(
                  controller: _detail,
                  maxLines: 4,
                  maxLength: 2000,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Details (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _secondary,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _secondary = v == true),
                  title: const Text(
                    'I confirm the email/phone on my account is current '
                    '(helps us verify high-risk packages)',
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit request'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
