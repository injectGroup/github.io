import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';

/// Phone editor: one input area — dial-code shortcut + national digits together.
class PhoneEditScreen extends StatefulWidget {
  const PhoneEditScreen({
    super.key,
    required this.session,
    this.auth,
  });

  final SessionState session;
  final AuthService? auth;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PhoneEditScreen(session: session, auth: auth),
      ),
    );
  }

  @override
  State<PhoneEditScreen> createState() => _PhoneEditScreenState();
}

class _PhoneEditScreenState extends State<PhoneEditScreen> {
  late PhoneDialCode _dial;
  late final TextEditingController _national;
  Timer? _debounce;
  bool _saving = false;
  String? _status;

  AuthService get _auth => widget.auth ?? AuthService();

  @override
  void initState() {
    super.initState();
    final stored = widget.session.profile.phone;
    _dial = PhoneDialCode.detect(stored) ??
        PhoneDialCode.fromCorridor(widget.session.corridor);
    _national = TextEditingController(
      text: PhoneDialCode.nationalNumber(stored, _dial),
    );
    _national.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _national.removeListener(_onChanged);
    _national.dispose();
    super.dispose();
  }

  void _onChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persist(silent: true));
    });
  }

  Future<void> _persist({required bool silent}) async {
    final composed = PhoneDialCode.compose(_dial, _national.text);
    widget.session.patchProfile((cur) => cur.copyWith(phone: composed));
    try {
      await _auth.persistProfile(widget.session);
      if (!mounted) return;
      if (!silent) {
        setState(() => _status = 'Saved');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone number saved')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Couldn’t save');
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    }
  }

  Future<void> _onSavePressed() async {
    _debounce?.cancel();
    setState(() => _saving = true);
    await _persist(silent: false);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final preview = PhoneDialCode.compose(_dial, _national.text);

    return Scaffold(
      appBar: AppBar(title: const Text('Phone')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Mobile number',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'One number — pick UK or Nigeria, then type the rest.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              // Why: single outlined control so the dial code + digits read as
              // one phone number, not two separate fields.
              TextField(
                controller: _national,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d\s]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Phone number',
                  hintText: _dial == PhoneDialCode.uk
                      ? '7700 900123'
                      : '801 234 5678',
                  helperText: 'Without the leading 0',
                  border: const OutlineInputBorder(),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 0,
                    minHeight: 0,
                  ),
                  prefixIcon: _DialCodePrefix(
                    dial: _dial,
                    onChanged: (next) {
                      setState(() => _dial = next);
                      _onChanged();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.phone_iphone, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          preview.isEmpty ? '—' : preview,
                          style: textTheme.titleSmall,
                        ),
                      ),
                      if (_status != null)
                        Text(
                          _status!,
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _saving ? null : _onSavePressed,
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact flag + dial-code menu embedded inside the phone [TextField].
class _DialCodePrefix extends StatelessWidget {
  const _DialCodePrefix({
    required this.dial,
    required this.onChanged,
  });

  final PhoneDialCode dial;
  final ValueChanged<PhoneDialCode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: PopupMenuButton<PhoneDialCode>(
        tooltip: 'Country code',
        initialValue: dial,
        onSelected: onChanged,
        itemBuilder: (context) => PhoneDialCode.values
            .map(
              (d) => PopupMenuItem(
                value: d,
                child: Text(d.menuLabel),
              ),
            )
            .toList(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${dial.flag}  ${dial.code}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Icon(
                Icons.arrow_drop_down,
                color: scheme.onSurfaceVariant,
              ),
              Container(
                width: 1,
                height: 28,
                margin: const EdgeInsets.only(left: 4),
                color: scheme.outlineVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
