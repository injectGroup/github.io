import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pref prefix for first-open memory of background intros.
const kAppSectionIntroSeenPrefix = 'app_section_intro_seen_';

/// Titled intro on the page background (no card chrome).
///
/// Why: Explanatory copy (Discover about-text, Journey overview) should sit on
/// the scaffold background; only actionable sections use [AppSectionCard].
/// By default the intro shows on the first open of that page, then stays
/// hidden so repeat visits stay dense. See `docs/design/shell-section-cards.md`.
class AppSectionIntro extends StatefulWidget {
  const AppSectionIntro({
    super.key,
    required this.title,
    required this.child,
    this.storageKey,
    this.hideAfterFirstOpen = true,
  });

  final String title;
  final Widget child;

  /// Stable id for first-open memory. Defaults to a slug of [title].
  final String? storageKey;

  /// When true (default), hide after this intro has been opened once.
  /// Set false for live status copy that must stay (e.g. Journey Overview).
  final bool hideAfterFirstOpen;

  /// Resolved SharedPreferences key for tests and reopen helpers.
  String get prefsKey {
    final custom = storageKey?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom.startsWith(kAppSectionIntroSeenPrefix)
          ? custom
          : '$kAppSectionIntroSeenPrefix$custom';
    }
    final slug = title
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return '$kAppSectionIntroSeenPrefix$slug';
  }

  @override
  State<AppSectionIntro> createState() => _AppSectionIntroState();
}

class _AppSectionIntroState extends State<AppSectionIntro> {
  bool _ready = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (!widget.hideAfterFirstOpen) {
      _ready = true;
      _visible = true;
      return;
    }
    _loadAndMaybeMarkSeen();
  }

  @override
  void didUpdateWidget(covariant AppSectionIntro oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keyChanged = oldWidget.prefsKey != widget.prefsKey;
    final modeChanged =
        oldWidget.hideAfterFirstOpen != widget.hideAfterFirstOpen;
    if (!keyChanged && !modeChanged) return;
    if (!widget.hideAfterFirstOpen) {
      setState(() {
        _ready = true;
        _visible = true;
      });
      return;
    }
    setState(() {
      _ready = false;
      _visible = false;
    });
    _loadAndMaybeMarkSeen();
  }

  Future<void> _loadAndMaybeMarkSeen() async {
    final prefs = await SharedPreferences.getInstance();
    final key = widget.prefsKey;
    final seen = prefs.getBool(key) ?? false;
    if (!seen) {
      // Why: mark during the first open so the next visit starts hidden.
      await prefs.setBool(key, true);
    }
    if (!mounted) return;
    setState(() {
      _ready = true;
      _visible = !seen;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || !_visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: GudGideChromeText.sectionTitle(context)),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            style: GudGideChromeText.body(context),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

/// Titled foreground section card for actionable blocks on primary tab shells.
///
/// Why: Keep one chrome recipe for interactive sections so shell screens stay
/// legible and do not drift back to a flat unsectioned stream.
/// See `docs/design/shell-section-cards.md`.
class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    super.key,
    this.title,
    required this.child,
    this.bottomPadding = 8,
    this.trailing,
    this.titleColor,
  });

  /// Section label (Profile / Journey chrome). Null skips the title row — same
  /// cream card, for groups that only need the card surface (e.g. Chat Lounge).
  final String? title;
  final Widget child;

  /// Inner bottom inset. Profile rows with ListTiles use 8; denser blocks may use 14.
  final double bottomPadding;

  /// Optional header action (e.g. dismiss on help cards).
  final Widget? trailing;

  /// Override title color (e.g. primary/gold link for Private AI).
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = title?.trim();
    final showTitle = label != null && label.isNotEmpty;
    final titleStyle = GudGideChromeText.sectionTitle(context)?.copyWith(
      color: titleColor,
    );
    // Why: ListTiles paint ink on the nearest Material — a DecoratedBox color
    // above them hid splashes and tripped Flutter's ListTile assertion.
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            showTitle ? 14 : 10,
            trailing == null ? 16 : 8,
            bottomPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(label, style: titleStyle),
                    ),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 4),
              ] else if (trailing != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: trailing!,
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
