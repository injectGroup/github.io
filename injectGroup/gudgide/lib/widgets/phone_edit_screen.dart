import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/change_policy_note.dart';
import 'package:gudgide/widgets/digit_code_field.dart';
import 'package:gudgide/widgets/field_check_message.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/number_confirm_panel.dart';

/// Phone editor for one country dial (UK or Nigeria) using digit cells.
///
/// Nothing is saved while typing — only Confirm persists. After a successful
/// confirm the button stays gray until a digit changes again.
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
  static const int nationalLength = InputValidators.phoneNationalLength;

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
  late String? _confirmedNational;
  bool _busy = false;
  bool _edited = false;

  AuthService get _auth => widget.auth ?? AuthService();

  String get _slotId =>
      widget.dial == PhoneDialCode.uk ? 'phone-uk' : 'phone-ng';

  String get _policyField => widget.dial == PhoneDialCode.uk
      ? ProfileField.phoneUk
      : ProfileField.phoneNg;

  FieldCheck get _check => InputValidators.phoneNational(_national, widget.dial);

  bool get _isConfirmed {
    final confirmed = _confirmedNational;
    return confirmed != null && confirmed.isNotEmpty && confirmed == _national;
  }

  bool get _canConfirm => !_busy && _check.isOk && !_isConfirmed;

  @override
  void initState() {
    super.initState();
    final profile = widget.session.profile;
    final stored = widget.dial == PhoneDialCode.uk
        ? profile.resolvedPhoneUk()
        : profile.resolvedPhoneNg();
    _national = PhoneDialCode.nationalNumber(stored, widget.dial);
    // Why: only a server-stamped phone counts as already confirmed; legacy
    // numbers with no stamp can be confirmed once.
    final stamped = profile.metaFor(_policyField).confirmedAt != null;
    _confirmedNational = stamped && _national.isNotEmpty ? _national : null;
  }

  @override
  void dispose() {
    InlineNoticeManager.instance.clear(_slotId);
    super.dispose();
  }

  void _onChanged(String national) {
    if (national == _national) return;
    setState(() {
      _national = national;
      _edited = true;
    });
    InlineNoticeManager.instance.clear(_slotId);
  }

  Future<void> _writeProfile(String national) async {
    final composed = PhoneDialCode.compose(widget.dial, national);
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
    await _auth.persistProfile(widget.session, stampFields: [_policyField]);
  }

  Future<void> _onConfirmPressed() async {
    if (!_canConfirm) return;
    final submitted = _national;
    setState(() => _busy = true);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final result = await runSimulatedNumberConfirm(
      slotId: _slotId,
      subjectLabel: 'phone number',
      persist: () => _writeProfile(submitted),
      isMounted: () => mounted,
      verifyDelay: reduceMotion
          ? const Duration(milliseconds: 200)
          : const Duration(milliseconds: 1600),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == NumberConfirmPhase.confirmed) _confirmedNational = submitted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final preview = PhoneDialCode.compose(widget.dial, _national);
    final country = widget.dial == PhoneDialCode.uk ? 'UK' : 'Nigeria';
    final check = _check;
    final showCheck = (_edited || _isConfirmed) && _national.isNotEmpty;
    final inProgress = _national.length < PhoneEditScreen.nationalLength &&
        !RegExp(r'\D').hasMatch(_national);

    return Scaffold(
      appBar: AppBar(title: Text('$country phone')),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            keyboardAwareGap(context, resting: 24),
          ),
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
              if (showCheck) FieldCheckMessage(check: check, inProgress: inProgress),
              // Why: notice sits under the digit cells for this phone.
              InlineNoticeHost(slotId: _slotId),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      AppIcon(GudgideIcon.phone, color: scheme.primary),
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
              if (!_isConfirmed) ChangePolicyNote(field: _policyField),
              const Spacer(),
              FilledButton(
                onPressed: _canConfirm ? _onConfirmPressed : null,
                child: Text(
                  _busy
                      ? 'Checking…'
                      : _isConfirmed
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
