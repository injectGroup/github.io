import 'package:flutter/material.dart';

/// Full-screen text edit (replaces AlertDialog field editors).
class EditTextScreen extends StatefulWidget {
  const EditTextScreen({
    super.key,
    required this.title,
    required this.initialValue,
    this.hint,
    this.multiline = false,
  });

  final String title;
  final String initialValue;
  final String? hint;
  final bool multiline;

  /// Pushes this screen and returns the trimmed value on Save, or null on back.
  static Future<String?> open(
    BuildContext context, {
    required String title,
    required String initialValue,
    String? hint,
    bool multiline = false,
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditTextScreen(
          title: title,
          initialValue: initialValue,
          hint: hint,
          multiline: multiline,
        ),
      ),
    );
  }

  @override
  State<EditTextScreen> createState() => _EditTextScreenState();
}

class _EditTextScreenState extends State<EditTextScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(_controller.text.trim());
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
      onSubmitted: widget.multiline ? null : (_) => _save(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
        ],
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
                onPressed: _save,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
