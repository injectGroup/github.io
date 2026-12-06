import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// `TextField` with shared error / success feedback.
///
/// Why: errors appear only after the user has left the field once (or the
/// parent sets [showFeedback] on a submit attempt) so a fresh form is not red,
/// and success appears as soon as a value is edited into a valid shape. This
/// mirrors the web `:user-invalid` guidance — feedback follows interaction.
class ValidatedTextField extends StatefulWidget {
  const ValidatedTextField({
    super.key,
    required this.controller,
    required this.validator,
    this.label,
    this.hint,
    this.helperText,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enabled = true,
    this.autofocus = false,
    this.maxLength,
    this.maxLines = 1,
    this.suffixIcon,
    this.showFeedback = false,
    this.errorOverride,
    this.onChanged,
    this.onSubmitted,
    this.fieldKey,
  });

  final TextEditingController controller;
  final FieldCheck Function(String value) validator;
  final String? label;
  final String? hint;

  /// Shown while there is nothing to report.
  final String? helperText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool enabled;
  final bool autofocus;
  final int? maxLength;
  final int? maxLines;

  /// Replaces the success check (e.g. a password show/hide toggle).
  final Widget? suffixIcon;

  /// Force feedback now (parent pressed submit with this field invalid).
  final bool showFeedback;

  /// Server-side failure (wrong password, email taken) shown immediately;
  /// the parent clears it when the user edits the field.
  final String? errorOverride;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Key? fieldKey;

  @override
  State<ValidatedTextField> createState() => _ValidatedTextFieldState();
}

class _ValidatedTextFieldState extends State<ValidatedTextField> {
  bool _blurred = false;
  bool _edited = false;

  void _handleChanged(String value) {
    // Why: rebuild every edit so the check / error follows the live value.
    setState(() => _edited = true);
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = widget.controller.text;
    final check = widget.validator(value);
    final override = widget.errorOverride;
    final showError = override != null ||
        (check.isError && (_blurred || widget.showFeedback) && widget.enabled);
    final showSuccess =
        override == null && check.isOk && (_edited || _blurred) && widget.enabled;

    final Widget? suffix = widget.suffixIcon ??
        (showSuccess
            ? Padding(
                padding: const EdgeInsets.all(12),
                child: AppIcon(
                  GudgideIcon.checkCircle,
                  filled: true,
                  size: 20,
                  color: scheme.primary,
                ),
              )
            : null);

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (!focused && !_blurred) setState(() => _blurred = true);
      },
      child: TextField(
        key: widget.fieldKey,
        controller: widget.controller,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        obscureText: widget.obscureText,
        autocorrect: widget.autocorrect,
        enableSuggestions: widget.enableSuggestions,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        autofillHints: widget.autofillHints,
        inputFormatters: widget.inputFormatters,
        maxLength: widget.maxLength,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        onChanged: _handleChanged,
        onSubmitted: widget.onSubmitted,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          border: const OutlineInputBorder(),
          counterText: widget.maxLength == null ? null : '',
          errorText: showError ? (override ?? check.message) : null,
          helperText: showSuccess
              ? (check.message ?? widget.helperText)
              : widget.helperText,
          helperStyle: showSuccess && check.message != null
              ? TextStyle(color: scheme.primary)
              : null,
          suffixIcon: suffix,
        ),
      ),
    );
  }
}

/// Counter for free-text composers: stays hidden until the user is close to
/// [maxLength] so chat boxes stay clean but truncation is never silent.
Widget? nearLimitCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) {
  if (maxLength == null || currentLength < maxLength * 0.8) return null;
  final atLimit = currentLength >= maxLength;
  final scheme = Theme.of(context).colorScheme;
  return Text(
    atLimit ? 'Limit reached ($maxLength)' : '$currentLength / $maxLength',
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: atLimit ? scheme.error : scheme.onSurfaceVariant,
        ),
  );
}
