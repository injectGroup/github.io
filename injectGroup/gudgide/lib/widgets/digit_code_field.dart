import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Pin-style cells — one character per box (phones, NIN, passport, ID numbers).
class DigitCodeField extends StatefulWidget {
  const DigitCodeField({
    super.key,
    required this.length,
    required this.value,
    required this.onChanged,
    this.digitsOnly = true,
    this.autofillHints,
  });

  final int length;
  final String value;
  final ValueChanged<String> onChanged;

  /// When false, cells accept A–Z / 0–9 (passport / licence style).
  final bool digitsOnly;
  final Iterable<String>? autofillHints;

  @override
  State<DigitCodeField> createState() => _DigitCodeFieldState();
}

class _DigitCodeFieldState extends State<DigitCodeField> {
  late List<TextEditingController> _cells;
  late List<FocusNode> _focus;
  bool _distributing = false;
  bool _syncing = false;

  /// Set synchronously by the formatter so [_onCellChanged] can tell "user
  /// typed a rejected character" apart from "user deleted the cell".
  bool _rejectedThisEdit = false;
  String? _rejectedHint;

  @override
  void initState() {
    super.initState();
    _buildControllers(widget.value);
  }

  @override
  void didUpdateWidget(covariant DigitCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.length != widget.length) {
      _disposeControllers();
      _buildControllers(widget.value);
      return;
    }
    final joined = _joined;
    if (!_distributing &&
        !_syncing &&
        widget.value.replaceAll(RegExp(r'\s'), '') != joined) {
      _syncing = true;
      _applyRaw(0, widget.value, notify: false);
      _syncing = false;
    }
  }

  void _buildControllers(String raw) {
    final cleaned = _clean(raw);
    _cells = List.generate(
      widget.length,
      (i) => TextEditingController(
        text: i < cleaned.length ? cleaned[i] : '',
      ),
    );
    _focus = List.generate(widget.length, (_) => FocusNode());
    for (final node in _focus) {
      node.addListener(_selectAllOnFocus);
    }
  }

  void _disposeControllers() {
    for (final node in _focus) {
      node.removeListener(_selectAllOnFocus);
      node.dispose();
    }
    for (final c in _cells) {
      c.dispose();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  String get _joined => _cells.map((c) => c.text).join();

  String _clean(String raw) {
    final pattern = widget.digitsOnly ? RegExp(r'\D') : RegExp(r'[^A-Za-z0-9]');
    return raw.replaceAll(pattern, '').toUpperCase();
  }

  void _selectAllOnFocus() {
    for (var i = 0; i < _focus.length; i++) {
      if (_focus[i].hasFocus && _cells[i].text.isNotEmpty) {
        _cells[i].selection = TextSelection(
          baseOffset: 0,
          extentOffset: _cells[i].text.length,
        );
      }
    }
  }

  /// Characters that are plain formatting when pasted (spaces, dashes) are not
  /// worth an error — everything else the cell refuses is reported.
  TextEditingValue _filterCell(TextEditingValue oldValue, TextEditingValue next) {
    final upper = next.text.toUpperCase();
    final allowed = widget.digitsOnly ? RegExp(r'[0-9]') : RegExp(r'[A-Z0-9]');
    final kept = StringBuffer();
    var rejected = false;
    for (final rune in upper.runes) {
      final ch = String.fromCharCode(rune);
      if (allowed.hasMatch(ch)) {
        kept.write(ch);
      } else if (!RegExp(r'[\s\-]').hasMatch(ch)) {
        rejected = true;
      }
    }
    final text = kept.toString();
    // Why: assigned on every run — when a rejected character leaves the cell
    // unchanged, onChanged never fires, so a stale `true` would swallow the
    // hint-clearing and focus-back logic of the next real edit.
    _rejectedThisEdit = rejected;
    if (rejected) {
      final hint = widget.digitsOnly
          ? 'Numbers only — letters and symbols are not allowed here'
          : 'Letters and numbers only — no spaces or symbols';
      // Why: formatters run mid-build of the text field; defer the setState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _rejectedHint = hint);
      });
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onCellChanged(int index, String value) {
    final wasRejected = _rejectedThisEdit;
    _rejectedThisEdit = false;
    if (!wasRejected && _rejectedHint != null) {
      setState(() => _rejectedHint = null);
    }
    _applyRaw(index, value);
    // Why: deleting a character walks the cursor back so repeated backspace
    // clears the whole number — the soft keyboard never sends a key event for
    // backspace on an empty cell, so react to the emptied cell instead.
    if (value.isEmpty && !wasRejected && index > 0) {
      _focus[index - 1].requestFocus();
    }
  }

  void _emit() {
    if (_syncing) return;
    widget.onChanged(_joined);
  }

  void _applyRaw(int start, String raw, {bool notify = true}) {
    final only = _clean(raw);
    _distributing = true;
    try {
      if (only.isEmpty) {
        _cells[start].clear();
      } else {
        for (var i = 0; i < only.length && start + i < _cells.length; i++) {
          _cells[start + i].text = only[i];
        }
        final next = start + only.length;
        if (next < _focus.length) {
          _focus[next].requestFocus();
        } else {
          _focus.last.unfocus();
        }
      }
    } finally {
      _distributing = false;
    }
    if (notify) _emit();
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (_cells[index].text.isNotEmpty) return KeyEventResult.ignored;
    if (index == 0) return KeyEventResult.ignored;
    _cells[index - 1].clear();
    _focus[index - 1].requestFocus();
    _emit();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final cells = Row(
      children: List.generate(widget.length, (i) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: Focus(
              onKeyEvent: (_, event) => _onKey(i, event),
              child: TextField(
                controller: _cells[i],
                focusNode: _focus[i],
                keyboardType: widget.digitsOnly
                    ? TextInputType.number
                    : TextInputType.visiblePassword,
                textCapitalization: widget.digitsOnly
                    ? TextCapitalization.none
                    : TextCapitalization.characters,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
                autofillHints: i == 0 ? widget.autofillHints : null,
                inputFormatters: [
                  TextInputFormatter.withFunction(_filterCell),
                ],
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                  counterText: '',
                ),
                onChanged: (value) => _onCellChanged(i, value),
              ),
            ),
          ),
        );
      }),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cells,
        if (_rejectedHint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _rejectedHint!,
                style: textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
          ),
      ],
    );
  }
}
