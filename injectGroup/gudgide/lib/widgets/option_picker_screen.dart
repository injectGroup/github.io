import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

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
                ? AppIcon(GudgideIcon.check, color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () => Navigator.of(context).pop(option.value),
          );
        },
      ),
    );
  }
}

/// Full-screen searchable single-choice list (nationality / residence).
class SearchableOptionPickerScreen<T> extends StatefulWidget {
  const SearchableOptionPickerScreen({
    super.key,
    required this.title,
    required this.options,
    this.selected,
    this.searchHint = 'Search…',
    this.suggested,
  });

  final String title;
  final List<PickerOption<T>> options;
  final T? selected;
  final String searchHint;

  /// Optional shortcuts shown when the query is empty.
  final List<PickerOption<T>>? suggested;

  static Future<T?> open<T>(
    BuildContext context, {
    required String title,
    required List<PickerOption<T>> options,
    T? selected,
    String searchHint = 'Search…',
    List<PickerOption<T>>? suggested,
  }) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => SearchableOptionPickerScreen<T>(
          title: title,
          options: options,
          selected: selected,
          searchHint: searchHint,
          suggested: suggested,
        ),
      ),
    );
  }

  @override
  State<SearchableOptionPickerScreen<T>> createState() =>
      _SearchableOptionPickerScreenState<T>();
}

class _SearchableOptionPickerScreenState<T>
    extends State<SearchableOptionPickerScreen<T>> {
  final _query = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<PickerOption<T>> get _filtered {
    final q = _filter.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return widget.options
        .where((o) => o.label.toLowerCase().contains(q))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final suggested = widget.suggested;
    final showSuggested =
        _filter.trim().isEmpty && suggested != null && suggested.isNotEmpty;
    final filtered = _filtered;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const AppIcon(GudgideIcon.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (showSuggested) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      'Suggested',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  for (final option in suggested)
                    _tile(context, option),
                  const Divider(height: 24),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'All countries',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No matches. Try another spelling or code.'),
                  )
                else
                  for (var i = 0; i < filtered.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _tile(context, filtered[i]),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, PickerOption<T> option) {
    final isSelected = widget.selected != null && option.value == widget.selected;
    return ListTile(
      title: Text(option.label),
      trailing: isSelected
          ? AppIcon(GudgideIcon.check, color: Theme.of(context).colorScheme.primary,
            )
          : null,
      onTap: () => Navigator.of(context).pop(option.value),
    );
  }
}
