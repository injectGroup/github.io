import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/change_policy_note.dart';
import 'package:gudgide/widgets/digit_code_field.dart';
import 'package:gudgide/widgets/field_check_message.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/number_confirm_panel.dart';

/// Full-screen pin-style editor for NIN, passport, and ID numbers.
///
/// Nothing is saved while typing: [onSave] runs only when the user presses
/// Confirm. After a successful confirm the button stays gray until a cell
/// changes again.
class DigitCodeEditScreen extends StatefulWidget {
  const DigitCodeEditScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.length,
    required this.initialValue,
    required this.onSave,
    this.digitsOnly = true,
    this.helperText,
    this.prefix,
    this.autofillHints,
    this.confirmSubjectLabel,
    this.noticeSlotId,
    this.validator,
    this.policyField,
    this.confirmedValue,
  });

  final String title;
  final String subtitle;
  final int length;
  final String initialValue;
  final Future<void> Function(String value) onSave;
  final bool digitsOnly;
  final String? helperText;
  final Widget? prefix;
  final Iterable<String>? autofillHints;

  /// Shown in “Checking your …” / “… confirmed” copy.
  final String? confirmSubjectLabel;

  /// Slot for [InlineNoticeManager] (defaults from title).
  final String? noticeSlotId;

  /// Format check; defaults to "all [length] cells filled".
  final FieldCheck Function(String value)? validator;

  /// `ProfileField` key — shows the lock / cooldown reminder under the cells.
  final String? policyField;

  /// The value already confirmed on the server; Confirm stays gray while the
  /// cells still match it.
  final String? confirmedValue;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required String subtitle,
    required int length,
    required String initialValue,
    required Future<void> Function(String value) onSave,
    bool digitsOnly = true,
    String? helperText,
    Widget? prefix,
    Iterable<String>? autofillHints,
    String? confirmSubjectLabel,
    String? noticeSlotId,
    FieldCheck Function(String value)? validator,
    String? policyField,
    String? confirmedValue,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DigitCodeEditScreen(
          title: title,
          subtitle: subtitle,
          length: length,
          initialValue: initialValue,
          onSave: onSave,
          digitsOnly: digitsOnly,
          helperText: helperText,
          prefix: prefix,
          autofillHints: autofillHints,
          confirmSubjectLabel: confirmSubjectLabel,
          noticeSlotId: noticeSlotId,
          validator: validator,
          policyField: policyField,
          confirmedValue: confirmedValue,
        ),
      ),
    );
  }

  @override
  State<DigitCodeEditScreen> createState() => _DigitCodeEditScreenState();
}

class _DigitCodeEditScreenState extends State<DigitCodeEditScreen> {
  late String _value;
  late String? _confirmedValue;
  bool _busy = false;
  bool _edited = false;

  String get _subject =>
      widget.confirmSubjectLabel ?? widget.title.toLowerCase();

  String get _slotId =>
      widget.noticeSlotId ??
      'digit-${widget.title.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}';

  FieldCheck get _check {
    final custom = widget.validator;
    if (custom != null) return custom(_value);
    return _value.length == widget.length
        ? const FieldCheck.ok()
        : FieldCheck.error('Enter all ${widget.length} characters');
  }

  /// Why: Confirm means "I verified this value" — repeating it for the value
  /// already confirmed is meaningless, so it stays gray until an edit.
  bool get _isConfirmed {
    final confirmed = _confirmedValue;
    return confirmed != null && confirmed.isNotEmpty && confirmed == _value;
  }

  bool get _canConfirm => !_busy && _check.isOk && !_isConfirmed;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
    final confirmed = widget.confirmedValue;
    _confirmedValue = confirmed != null && confirmed.isNotEmpty ? confirmed : null;
  }

  @override
  void dispose() {
    InlineNoticeManager.instance.clear(_slotId);
    super.dispose();
  }

  void _onChanged(String next) {
    if (next == _value) return;
    setState(() {
      _value = next;
      _edited = true;
    });
    // Why: the old "confirmed" banner no longer describes what is on screen.
    InlineNoticeManager.instance.clear(_slotId);
  }

  Future<void> _onConfirmPressed() async {
    if (!_canConfirm) return;
    final submitted = _value;
    setState(() => _busy = true);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final result = await runSimulatedNumberConfirm(
      slotId: _slotId,
      subjectLabel: _subject,
      persist: () => widget.onSave(submitted),
      isMounted: () => mounted,
      verifyDelay: reduceMotion
          ? const Duration(milliseconds: 200)
          : const Duration(milliseconds: 1600),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == NumberConfirmPhase.confirmed) _confirmedValue = submitted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final check = _check;
    final showCheck = (_edited || _isConfirmed) && _value.isNotEmpty;
    final inProgress = _value.length < widget.length;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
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
              Text(widget.title, style: textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                widget.subtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              if (widget.prefix != null) ...[
                Align(alignment: Alignment.centerLeft, child: widget.prefix!),
                const SizedBox(height: 12),
              ],
              DigitCodeField(
                length: widget.length,
                value: _value,
                onChanged: _onChanged,
                digitsOnly: widget.digitsOnly,
                autofillHints: widget.autofillHints,
              ),
              if (widget.helperText != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.helperText!,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (showCheck)
                FieldCheckMessage(check: check, inProgress: inProgress),
              // Why: notice sits directly under the number cells it describes.
              InlineNoticeHost(slotId: _slotId),
              if (widget.policyField != null && !_isConfirmed)
                ChangePolicyNote(field: widget.policyField!),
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
