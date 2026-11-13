import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/digit_code_field.dart';
import 'package:gudgide/widgets/number_confirm_panel.dart';

/// Phone editor for one country dial (UK or Nigeria) using digit cells.
class PhoneEditScreen extends StatefulWidget {
  const PhoneEditScreen({
    super.key,
    required this.session,
    required this.dial,
    this.auth,
  });

  final SessionState session;
  final PhoneDialCode dial;
  final AuthService? auth;

  /// National mobiles (UK / NG) without trunk `0` are 10 digits.
  static const int nationalLength = 10;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required PhoneDialCode dial,
    AuthService? auth,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PhoneEditScreen(
          session: session,
          dial: dial,
          auth: auth,
        ),
      ),
    );
  }

  @override
  State<PhoneEditScreen> createState() => _PhoneEditScreenState();
}

class _PhoneEditScreenState extends State<PhoneEditScreen> {
  late String _national;
  Timer? _debounce;
  bool _busy = false;
  NumberConfirmPhase _phase = NumberConfirmPhase.idle;

  AuthService get _auth => widget.auth ?? AuthService();

  @override
  void initState() {
    super.initState();
    final profile = widget.session.profile;
    final stored = widget.dial == PhoneDialCode.uk
        ? profile.resolvedPhoneUk()
        : profile.resolvedPhoneNg();
    _national = PhoneDialCode.nationalNumber(stored, widget.dial);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String national) {
    setState(() {
      _national = national;
      if (_phase == NumberConfirmPhase.confirmed ||
          _phase == NumberConfirmPhase.failed) {
        _phase = NumberConfirmPhase.idle;
      }
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persistQuiet());
    });
  }

  Future<void> _writeProfile() async {
    final composed = PhoneDialCode.compose(widget.dial, _national);
    widget.session.patchProfile((cur) {
      final next = widget.dial == PhoneDialCode.uk
          ? cur.copyWith(phoneUk: composed)
          : cur.copyWith(phoneNg: composed);
      // Why: keep legacy [phone] as the primary corridor number for older gates.
      final primaryDial = PhoneDialCode.fromCorridor(widget.session.corridor);
      final primaryPhone = primaryDial == PhoneDialCode.uk
          ? (widget.dial == PhoneDialCode.uk ? composed : next.phoneUk)
          : (widget.dial == PhoneDialCode.nigeria ? composed : next.phoneNg);
      return next.copyWith(
        phone: primaryPhone.isNotEmpty ? primaryPhone : next.phone,
      );
    });
    await _auth.persistProfile(widget.session);
  }

  Future<void> _persistQuiet() async {
    try {
      await _writeProfile();
    } catch (_) {
      // Quiet auto-save — Confirm surfaces errors.
    }
  }

  Future<void> _onConfirmPressed() async {
    if (_national.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your phone number first')),
      );
      return;
    }
    _debounce?.cancel();
    setState(() => _busy = true);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final result = await runSimulatedNumberConfirm(
      persist: _writeProfile,
      isMounted: () => mounted,
      onPhase: (phase) {
        if (mounted) setState(() => _phase = phase);
      },
      verifyDelay: reduceMotion
          ? const Duration(milliseconds: 200)
          : const Duration(milliseconds: 1600),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == NumberConfirmPhase.confirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number confirmed')),
      );
    } else if (result == NumberConfirmPhase.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Couldn’t confirm phone number')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final preview = PhoneDialCode.compose(widget.dial, _national);
    final country = widget.dial == PhoneDialCode.uk ? 'UK' : 'Nigeria';
    final confirmed = _phase == NumberConfirmPhase.confirmed;

    return Scaffold(
      appBar: AppBar(title: Text('$country phone')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$country mobile',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Type each digit. You can keep both UK and Nigeria numbers for travel.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              InputDecorator(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  '${widget.dial.flag}  ${widget.dial.code}',
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 12),
              DigitCodeField(
                length: PhoneEditScreen.nationalLength,
                value: _national,
                onChanged: _onChanged,
                autofillHints: const [AutofillHints.telephoneNumberNational],
              ),
              const SizedBox(height: 8),
              Text(
                'Without the leading 0',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NumberConfirmPanel(
                phase: _phase,
                subjectLabel: 'phone number',
              ),
              const Spacer(),
              FilledButton(
                onPressed: _busy ? null : _onConfirmPressed,
                child: Text(
                  _busy
                      ? 'Checking…'
                      : confirmed
                          ? 'Confirmed'
                          : 'Confirm',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
