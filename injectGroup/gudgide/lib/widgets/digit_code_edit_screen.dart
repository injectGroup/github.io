import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/widgets/digit_code_field.dart';

/// Full-screen pin-style editor for phones, NIN, passport, and ID numbers.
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
        ),
      ),
    );
  }

  @override
  State<DigitCodeEditScreen> createState() => _DigitCodeEditScreenState();
}

class _DigitCodeEditScreenState extends State<DigitCodeEditScreen> {
  late String _value;
  Timer? _debounce;
  bool _saving = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String next) {
    setState(() => _value = next);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persist(silent: true));
    });
  }

  Future<void> _persist({required bool silent}) async {
    try {
      await widget.onSave(_value);
      if (!mounted) return;
      if (!silent) {
        setState(() => _status = 'Saved');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${widget.title} saved')),
        );
      } else {
        setState(() => _status = 'Saved');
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

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
              if (_status != null) ...[
                const SizedBox(height: 12),
                Text(
                  _status!,
                  style: textTheme.labelMedium?.copyWith(color: scheme.primary),
                ),
              ],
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
