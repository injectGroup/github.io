import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/change_policy_note.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Full-screen single-field text edit (replaces AlertDialog field editors).
///
/// Why: nothing is saved while typing — the bottom Save persists via [onSave],
/// stays gray until the text differs from the saved value and passes
/// [validator], then confirms with a snackbar before the route pops.
class EditTextScreen extends StatefulWidget {
  const EditTextScreen({
    super.key,
    required this.title,
    required this.initialValue,
    this.hint,
    this.multiline = false,
    this.onSave,
    this.validator,
    this.policyField,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
  });

  final String title;
  final String initialValue;
  final String? hint;
  final bool multiline;

  /// Persists the trimmed value; throw to surface "Save failed".
  final Future<void> Function(String value)? onSave;

  /// Format check; defaults to a non-empty, 500-character text check.
  final FieldCheck Function(String value)? validator;

  /// `ProfileField` key — shows the lock / cooldown reminder above Save.
  final String? policyField;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;

  /// Pushes this screen and returns the trimmed value on Save, or null on back.
  static Future<String?> open(
    BuildContext context, {
    required String title,
    required String initialValue,
    String? hint,
    bool multiline = false,
    Future<void> Function(String value)? onSave,
    FieldCheck Function(String value)? validator,
    String? policyField,
    TextCapitalization textCapitalization = TextCapitalization.none,
    Iterable<String>? autofillHints,
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditTextScreen(
          title: title,
          initialValue: initialValue,
          hint: hint,
          multiline: multiline,
          onSave: onSave,
          validator: validator,
          policyField: policyField,
          textCapitalization: textCapitalization,
          autofillHints: autofillHints,
        ),
      ),
    );
  }

  @override
  State<EditTextScreen> createState() => _EditTextScreenState();
}

class _EditTextScreenState extends State<EditTextScreen> {
  late final TextEditingController _controller;
  late final String _initialTrimmed;
  bool _saving = false;
  bool _attemptedSave = false;

  FieldCheck _check(String value) {
    final custom = widget.validator;
    if (custom != null) return custom(value);
    return InputValidators.text(value, label: widget.title);
  }

  bool get _changed => _controller.text.trim() != _initialTrimmed;
  bool get _canSave => !_saving && _changed && _check(_controller.text).isOk;

  @override
  void initState() {
    super.initState();
    _initialTrimmed = widget.initialValue.trim();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) {
      setState(() => _attemptedSave = true);
      return;
    }
    final value = _controller.text.trim();
    setState(() => _saving = true);
    try {
      final onSave = widget.onSave;
      if (onSave != null) await onSave(value);
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved')),
      );
      // Why: brief beat so the confirmation is readable before the route pops.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.of(context).pop(value);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final field = ValidatedTextField(
      controller: _controller,
      validator: _check,
      autofocus: true,
      hint: widget.hint ?? widget.title,
      maxLines: widget.multiline ? null : 1,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      showFeedback: _attemptedSave,
      enabled: !_saving,
      onChanged: (_) => setState(() {}),
      onSubmitted: widget.multiline ? null : (_) => _save(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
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
              field,
              if (widget.policyField != null)
                ChangePolicyNote(field: widget.policyField!),
              const Spacer(),
              FilledButton(
                onPressed: _canSave ? _save : null,
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
