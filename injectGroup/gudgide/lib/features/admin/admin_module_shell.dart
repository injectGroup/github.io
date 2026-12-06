import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/widgets/app_icon.dart';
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
  final GudgideIcon? icon;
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
    // Why: without a Key, Flutter may reuse this State across Admin tabs;
    // reset when the module set or deep-link target changes.
    final modulesChanged = !_sameModuleIds(oldWidget.modules, widget.modules);
    final deepLinkChanged = widget.externalModuleId != null &&
        widget.externalModuleId != oldWidget.externalModuleId;
    if (modulesChanged || deepLinkChanged || !_hasModule(_selectedId)) {
      _selectedId = _resolveInitial();
    }
  }

  bool _sameModuleIds(List<AdminModule> a, List<AdminModule> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  bool _hasModule(String id) => widget.modules.any((m) => m.id == id);

  String _resolveInitial() {
    final external = widget.externalModuleId;
    if (external != null && _hasModule(external)) return external;
    final initial = widget.initialModuleId;
    if (initial != null && _hasModule(initial)) return initial;
    return widget.modules.first.id;
  }

  AdminModule get _selected {
    for (final m in widget.modules) {
      if (m.id == _selectedId) return m;
    }
    return widget.modules.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.title.trim().isNotEmpty || widget.blurb.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppSectionIntro(
              title: widget.title.isEmpty ? ' ' : widget.title,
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
                        : AppIcon(
                            m.icon!,
                            size: 18,
                            color: scheme.onSurface,
                            forceSvg: true,
                          ),
                    label: Text(m.label),
                    selected: m.id == selected.id,
                    onSelected: (_) => setState(() => _selectedId = m.id),
                    showCheckmark: false,
                    selectedColor: scheme.primary.withValues(alpha: 0.22),
                    backgroundColor:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    side: BorderSide(
                      color: m.id == selected.id
                          ? scheme.primary.withValues(alpha: 0.55)
                          : scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                    labelStyle: theme.textTheme.labelLarge?.copyWith(
                      color: m.id == selected.id
                          ? scheme.primary
                          : scheme.onSurface,
                      fontWeight: m.id == selected.id
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (selected.subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              selected.subtitle!,
              style: GudGideChromeText.description(context),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: selected.builder(context),
          ),
        ),
      ],
    );
  }
}
