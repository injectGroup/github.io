import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';

/// Phone editor: dial-code shortcut + one outlined cell per national digit.
class PhoneEditScreen extends StatefulWidget {
  const PhoneEditScreen({
    super.key,
    required this.session,
    this.auth,
  });

  final SessionState session;
  final AuthService? auth;

  /// National mobiles (UK / NG) without trunk `0` are 10 digits.
  static const int nationalLength = 10;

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
  late final List<TextEditingController> _digits;
  late final List<FocusNode> _focusNodes;
  Timer? _debounce;
  bool _saving = false;
  String? _status;
  bool _distributing = false;

  AuthService get _auth => widget.auth ?? AuthService();

  String get _nationalText =>
      _digits.map((c) => c.text).join().replaceAll(RegExp(r'\D'), '');

  @override
  void initState() {
    super.initState();
    final stored = widget.session.profile.phone;
    _dial = PhoneDialCode.detect(stored) ??
        PhoneDialCode.fromCorridor(widget.session.corridor);
    final national = PhoneDialCode.nationalNumber(stored, _dial);
    _digits = List.generate(
      PhoneEditScreen.nationalLength,
      (i) => TextEditingController(
        text: i < national.length ? national[i] : '',
      ),
    );
    _focusNodes = List.generate(
      PhoneEditScreen.nationalLength,
      (_) => FocusNode(),
    );
    for (final node in _focusNodes) {
      node.addListener(_onFocusSelectAll);
    }
    for (final c in _digits) {
      c.addListener(_onChanged);
    }
  }

  void _onFocusSelectAll() {
    for (var i = 0; i < _focusNodes.length; i++) {
      if (_focusNodes[i].hasFocus && _digits[i].text.isNotEmpty) {
        _digits[i].selection = TextSelection(
          baseOffset: 0,
          extentOffset: _digits[i].text.length,
        );
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final node in _focusNodes) {
      node.removeListener(_onFocusSelectAll);
      node.dispose();
    }
    for (final c in _digits) {
      c.removeListener(_onChanged);
      c.dispose();
    }
    super.dispose();
  }

  void _onChanged() {
    if (_distributing) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persist(silent: true));
    });
    setState(() {});
  }

  Future<void> _persist({required bool silent}) async {
    final composed = PhoneDialCode.compose(_dial, _nationalText);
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

  void _applyDigitsFrom(int start, String raw) {
    final only = raw.replaceAll(RegExp(r'\D'), '');
    if (only.isEmpty) {
      _digits[start].clear();
      _onChanged();
      return;
    }

    _distributing = true;
    try {
      for (var i = 0; i < only.length && start + i < _digits.length; i++) {
        _digits[start + i].text = only[i];
      }
      final next = start + only.length;
      if (next < _focusNodes.length) {
        _focusNodes[next].requestFocus();
      } else {
        _focusNodes.last.unfocus();
      }
    } finally {
      _distributing = false;
    }
    _onChanged();
  }

  KeyEventResult _onDigitKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (_digits[index].text.isNotEmpty) return KeyEventResult.ignored;
    if (index == 0) return KeyEventResult.ignored;
    _digits[index - 1].clear();
    _focusNodes[index - 1].requestFocus();
    _onChanged();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final preview = PhoneDialCode.compose(_dial, _nationalText);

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
                'One number — pick UK or Nigeria, then type each digit.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Phone number',
                style: textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              // Why: dial code stays a shortcut; each national digit is its own
              // cell so length and typos are obvious (not one free-text field).
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DialCodeChip(
                    dial: _dial,
                    onChanged: (next) {
                      setState(() => _dial = next);
                      _onChanged();
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = 6.0;
                        final count = PhoneEditScreen.nationalLength;
                        final cell = ((constraints.maxWidth -
                                    gap * (count - 1)) /
                                count)
                            .clamp(28.0, 44.0);
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: List.generate(count, (i) {
                            return SizedBox(
                              width: cell,
                              child: Focus(
                                onKeyEvent: (_, event) =>
                                    _onDigitKey(i, event),
                                child: TextField(
                                  controller: _digits[i],
                                  focusNode: _focusNodes[i],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: textTheme.titleMedium,
                                  autofillHints: i == 0
                                      ? const [
                                          AutofillHints.telephoneNumberNational,
                                        ]
                                      : null,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    counterText: '',
                                  ),
                                  onChanged: (value) =>
                                      _applyDigitsFrom(i, value),
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                  ),
                ],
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

/// Compact flag + dial-code menu beside the digit cells.
class _DialCodeChip extends StatelessWidget {
  const _DialCodeChip({
    required this.dial,
    required this.onChanged,
  });

  final PhoneDialCode dial;
  final ValueChanged<PhoneDialCode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<PhoneDialCode>(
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
      child: InputDecorator(
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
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
          ],
        ),
      ),
    );
  }
}
