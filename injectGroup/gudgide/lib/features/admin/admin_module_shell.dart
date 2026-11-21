import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// One selectable module inside an Admin section tab.
class AdminModule {
  const AdminModule({
    required this.id,
    required this.label,
    required this.builder,
    this.subtitle,
    this.icon,
  });

  final String id;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final WidgetBuilder builder;
}

/// Modular Admin tab: module chips + one focused panel (not an endless stack).
class AdminModuleShell extends StatefulWidget {
  const AdminModuleShell({
    super.key,
    required this.title,
    required this.blurb,
    required this.modules,
    this.initialModuleId,
    this.externalModuleId,
  });

  final String title;
  final String blurb;
  final List<AdminModule> modules;
  final String? initialModuleId;

  /// When [AdminFocus] requests a module, parent updates this.
  final String? externalModuleId;

  @override
  State<AdminModuleShell> createState() => _AdminModuleShellState();
}

class _AdminModuleShellState extends State<AdminModuleShell> {
  late String _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = _resolveInitial();
  }

  @override
  void didUpdateWidget(covariant AdminModuleShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalModuleId != null &&
        widget.externalModuleId != oldWidget.externalModuleId &&
        widget.modules.any((m) => m.id == widget.externalModuleId)) {
      _selectedId = widget.externalModuleId!;
    }
  }

  String _resolveInitial() {
    final external = widget.externalModuleId;
    if (external != null &&
        widget.modules.any((m) => m.id == external)) {
      return external;
    }
    final initial = widget.initialModuleId;
    if (initial != null && widget.modules.any((m) => m.id == initial)) {
      return initial;
    }
    return widget.modules.first.id;
  }

  AdminModule get _selected =>
      widget.modules.firstWhere((m) => m.id == _selectedId);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AppSectionIntro(
            title: widget.title,
            child: Text(widget.blurb),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final m in widget.modules)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    avatar: m.icon == null
                        ? null
                        : Icon(m.icon, size: 18),
                    label: Text(m.label),
                    selected: m.id == _selectedId,
                    onSelected: (_) => setState(() => _selectedId = m.id),
                    showCheckmark: false,
                    selectedColor:
                        theme.colorScheme.primary.withValues(alpha: 0.18),
                    labelStyle: theme.textTheme.labelLarge?.copyWith(
                      color: m.id == _selectedId
                          ? theme.colorScheme.primary
                          : GudGideChromeText.color(context),
                      fontWeight: m.id == _selectedId
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_selected.subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              _selected.subtitle!,
              style: GudGideChromeText.description(context),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _selected.builder(context),
          ),
        ),
      ],
    );
  }
}
