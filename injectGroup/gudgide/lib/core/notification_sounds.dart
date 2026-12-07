/// Built-in gudgide notification tones.
///
/// Why: members pick message vs system tones in Settings; OS channels and
/// in-app preview share the soft ids (`tide` / `haze` / `ember`). Workspace
/// calendar reminders use a separate Settings pick (default [alarmDefault]
/// `beacon`) so the loud alarm is findable without forcing it onto chat banners.
enum GudgideNotificationSound {
  tide,
  haze,
  ember,
  beacon;

  String get id => name;

  String get label => switch (this) {
        GudgideNotificationSound.tide => 'Tide',
        GudgideNotificationSound.haze => 'Haze',
        GudgideNotificationSound.ember => 'Ember',
        GudgideNotificationSound.beacon => 'Beacon',
      };

  String get subtitle => switch (this) {
        GudgideNotificationSound.tide => 'Soft rising chime — default for chat',
        GudgideNotificationSound.haze => 'Gentle low tone — default for system',
        GudgideNotificationSound.ember => 'Warm mid chime',
        GudgideNotificationSound.beacon =>
          'Loud dual-tone alarm — default for calendar',
      };

  /// Soft chat/system pickers only — Beacon is offered under Calendar alarm.
  bool get isSoftTone => this != GudgideNotificationSound.beacon;

  /// Flutter asset path for in-app preview / foreground play.
  String get assetPath => 'assets/sounds/gg_$id.wav';

  /// Android `res/raw` + iOS bundle filename (no path).
  String get platformFileName => 'gg_$id';

  static const GudgideNotificationSound messageDefault =
      GudgideNotificationSound.tide;
  static const GudgideNotificationSound systemDefault =
      GudgideNotificationSound.haze;

  /// Default Workspace calendar / deadline alarm.
  static const GudgideNotificationSound alarmDefault =
      GudgideNotificationSound.beacon;

  /// Tones shown in Settings for message and system notification picks.
  static Iterable<GudgideNotificationSound> get softSelectable =>
      values.where((tone) => tone.isSoftTone);

  /// Tones shown in Settings for calendar reminder alarms (includes Beacon).
  static Iterable<GudgideNotificationSound> get alarmSelectable => values;

  static GudgideNotificationSound fromId(
    String? raw, {
    required GudgideNotificationSound fallback,
  }) {
    final id = (raw ?? '').trim().toLowerCase();
    for (final tone in GudgideNotificationSound.values) {
      if (tone.id == id) return tone;
    }
    return fallback;
  }
}
