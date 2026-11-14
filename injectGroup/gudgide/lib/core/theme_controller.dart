import 'package:flutter/material.dart';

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

  IconData get icon => switch (_mode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      };
}
