/// Built-in gudgide notification tones.
///
/// Why: members pick message vs system tones in Settings; OS channels and
/// in-app preview share the same soft ids (`tide` / `haze` / `ember`).
/// Workspace calendar reminders use [alarmDefault] (`beacon`) — a louder,
/// dual-tone alarm that is not offered for chat/system picks.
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
          'Loud dual-tone alarm — calendar reminders',
      };

  /// Soft chat/system pickers only — Beacon is alarm-class, not a banner chime.
  bool get isSoftTone => this != GudgideNotificationSound.beacon;

  /// Flutter asset path for in-app preview / foreground play.
  String get assetPath => 'assets/sounds/gg_$id.wav';

  /// Android `res/raw` + iOS bundle filename (no path).
  String get platformFileName => 'gg_$id';

  static const GudgideNotificationSound messageDefault =
      GudgideNotificationSound.tide;
  static const GudgideNotificationSound systemDefault =
      GudgideNotificationSound.haze;

  /// Fixed Workspace calendar / deadline alarm (not member-selectable yet).
  static const GudgideNotificationSound alarmDefault =
      GudgideNotificationSound.beacon;

  /// Tones shown in Settings for message and system notification picks.
  static Iterable<GudgideNotificationSound> get softSelectable =>
      values.where((tone) => tone.isSoftTone);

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
