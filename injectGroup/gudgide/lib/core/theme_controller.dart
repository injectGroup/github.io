import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';

/// Holds user appearance preference (system / light / dark).
///
/// Why: theme mode must outlive individual screens so onboarding and Profile
/// share one control without plumbing ThemeMode through every route.
/// Optional Silver Contributor profile accent (utility unlock).
enum ProfileAccentTheme { standard, goldWash, sage }

class ThemeController extends ChangeNotifier {
  ThemeController({ThemeMode initial = ThemeMode.system}) : _mode = initial;

  ThemeMode _mode;
  ProfileAccentTheme _accent = ProfileAccentTheme.standard;

  ThemeMode get mode => _mode;
  ProfileAccentTheme get accent => _accent;

  void setMode(ThemeMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }

  void setAccent(ProfileAccentTheme accent) {
    if (_accent == accent) return;
    _accent = accent;
    notifyListeners();
  }

  void cycle() {
    setMode(switch (_mode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    });
  }

  String get label => switch (_mode) {
        ThemeMode.system => 'System',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  GudgideIcon get icon => switch (_mode) {
        ThemeMode.system => GudgideIcon.themeAuto,
        ThemeMode.light => GudgideIcon.themeLight,
        ThemeMode.dark => GudgideIcon.themeDark,
      };
}
