import 'package:flutter/material.dart';

/// One row in a full-screen option list.
class PickerOption<T> {
  const PickerOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Full-screen single-choice list (replaces modal bottom sheet pickers).
class OptionPickerScreen<T> extends StatelessWidget {
  const OptionPickerScreen({
    super.key,
    required this.title,
    required this.options,
    this.selected,
  });

  final String title;
  final List<PickerOption<T>> options;
  final T? selected;

  static Future<T?> open<T>(
    BuildContext context, {
    required String title,
    required List<PickerOption<T>> options,
    T? selected,
  }) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => OptionPickerScreen<T>(
          title: title,
          options: options,
          selected: selected,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: options.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final option = options[index];
          final isSelected = selected != null && option.value == selected;
          return ListTile(
            title: Text(option.label),
            trailing: isSelected
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () => Navigator.of(context).pop(option.value),
          );
        },
      ),
    );
  }
}
