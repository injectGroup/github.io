import 'dart:async';

import 'package:flutter/material.dart';

/// Full-screen text edit (replaces AlertDialog field editors).
///
/// Why: only a bottom Save — AppBar Save was redundant. Typing can auto-save
/// via [onAutoSave]; explicit Save always shows confirmation feedback.
class EditTextScreen extends StatefulWidget {
  const EditTextScreen({
    super.key,
    required this.title,
    required this.initialValue,
    this.hint,
    this.multiline = false,
    this.onAutoSave,
  });

  final String title;
  final String initialValue;
  final String? hint;
  final bool multiline;

  /// Debounced persist while typing (optional).
  final Future<void> Function(String value)? onAutoSave;

  /// Pushes this screen and returns the trimmed value on Save, or null on back.
  static Future<String?> open(
    BuildContext context, {
    required String title,
    required String initialValue,
    String? hint,
    bool multiline = false,
    Future<void> Function(String value)? onAutoSave,
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditTextScreen(
          title: title,
          initialValue: initialValue,
          hint: hint,
          multiline: multiline,
          onAutoSave: onAutoSave,
        ),
      ),
    );
  }

  @override
  State<EditTextScreen> createState() => _EditTextScreenState();
}

class _EditTextScreenState extends State<EditTextScreen> {
  late final TextEditingController _controller;
  Timer? _debounce;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    final autoSave = widget.onAutoSave;
    if (autoSave == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(autoSave(_controller.text.trim()));
    });
  }

  Future<void> _save() async {
    _debounce?.cancel();
    final value = _controller.text.trim();
    setState(() => _saving = true);
    try {
      final autoSave = widget.onAutoSave;
      if (autoSave != null) await autoSave(value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved')),
      );
      // Why: brief beat so the confirmation is readable before the route pops.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.of(context).pop(value);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: _controller,
      autofocus: true,
      maxLines: widget.multiline ? null : 1,
      expands: widget.multiline,
      textAlignVertical:
          widget.multiline ? TextAlignVertical.top : TextAlignVertical.center,
      decoration: InputDecoration(
        hintText: widget.hint ?? widget.title,
        border: const OutlineInputBorder(),
        alignLabelWithHint: widget.multiline,
      ),
      onSubmitted: widget.multiline || _saving ? null : (_) => _save(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.multiline) Expanded(child: field) else field,
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
