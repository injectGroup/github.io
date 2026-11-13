import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/digit_code_field.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/number_confirm_panel.dart';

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
    this.confirmSubjectLabel,
    this.noticeSlotId,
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
  bool _busy = false;
  NumberConfirmPhase _phase = NumberConfirmPhase.idle;

  String get _subject =>
      widget.confirmSubjectLabel ?? widget.title.toLowerCase();

  String get _slotId =>
      widget.noticeSlotId ??
      'digit-${widget.title.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}';

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    InlineNoticeManager.instance.clear(_slotId);
    super.dispose();
  }

  void _onChanged(String next) {
    setState(() {
      _value = next;
      if (_phase != NumberConfirmPhase.idle) {
        _phase = NumberConfirmPhase.idle;
      }
    });
    InlineNoticeManager.instance.clear(_slotId);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persistQuiet());
    });
  }

  Future<void> _persistQuiet() async {
    try {
      await widget.onSave(_value);
    } catch (_) {
      // Quiet auto-save — confirm path surfaces errors.
    }
  }

  Future<void> _onConfirmPressed() async {
    if (_value.trim().isEmpty) {
      InlineNoticeManager.instance.error(
        _slotId,
        'Enter your $_subject first',
      );
      return;
    }
    _debounce?.cancel();
    setState(() => _busy = true);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final result = await runSimulatedNumberConfirm(
      slotId: _slotId,
      subjectLabel: _subject,
      persist: () => widget.onSave(_value),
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
    if (result == NumberConfirmPhase.failed) {
      // Banner already shown by manager.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final confirmed = _phase == NumberConfirmPhase.confirmed;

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
              // Why: notice sits directly under the number cells it describes.
              InlineNoticeHost(slotId: _slotId),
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
