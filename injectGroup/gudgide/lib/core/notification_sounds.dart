/// Built-in soothing gudgide notification tones.
///
/// Why: members pick message vs system tones in Settings; OS channels and
/// in-app preview share the same ids (`tide` / `haze` / `ember`).
enum GudgideNotificationSound {
  tide,
  haze,
  ember;

  String get id => name;

  String get label => switch (this) {
        GudgideNotificationSound.tide => 'Tide',
        GudgideNotificationSound.haze => 'Haze',
        GudgideNotificationSound.ember => 'Ember',
      };

  String get subtitle => switch (this) {
        GudgideNotificationSound.tide => 'Soft rising chime — default for chat',
        GudgideNotificationSound.haze => 'Gentle low tone — default for system',
        GudgideNotificationSound.ember => 'Warm mid chime',
      };

  /// Flutter asset path for in-app preview / foreground play.
  String get assetPath => 'assets/sounds/gg_$id.wav';

  /// Android `res/raw` + iOS bundle filename (no path).
  String get platformFileName => 'gg_$id';

  static const GudgideNotificationSound messageDefault =
      GudgideNotificationSound.tide;
  static const GudgideNotificationSound systemDefault =
      GudgideNotificationSound.haze;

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
