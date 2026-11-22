import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'ios_liquid_glass_method_channel.dart';

/// Platform-side contract for the optional native iOS 26+ tab-shell module.
///
/// Capability detection (native/shader/frosted tier selection) is pure Dart
/// and lives in `LiquidGlassPlatform` — only the `UITabBarController`
/// overlay needs an actual platform channel.
abstract class IosLiquidGlassPlatform extends PlatformInterface {
  /// Constructs a IosLiquidGlassPlatform.
  IosLiquidGlassPlatform() : super(token: _token);

  static final Object _token = Object();

  static IosLiquidGlassPlatform _instance =
      MethodChannelIosLiquidGlass();

  /// The default instance of [IosLiquidGlassPlatform] to use.
  ///
  /// Defaults to [MethodChannelIosLiquidGlass].
  static IosLiquidGlassPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [IosLiquidGlassPlatform] when
  /// they register themselves.
  static set instance(IosLiquidGlassPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Tab-selection events reported by the native tab bar.
  Stream<int> get onTabSelected {
    throw UnimplementedError('onTabSelected has not been implemented.');
  }

  Future<void> dartReady() {
    throw UnimplementedError('dartReady() has not been implemented.');
  }

  Future<void> installShell(List<Map<String, Object?>> tabs) {
    throw UnimplementedError('installShell() has not been implemented.');
  }

  Future<void> uninstallShell() {
    throw UnimplementedError('uninstallShell() has not been implemented.');
  }

  Future<void> setTabBarVisible(bool visible) {
    throw UnimplementedError(
      'setTabBarVisible() has not been implemented.',
    );
  }

  Future<void> setSelectedIndex(int index) {
    throw UnimplementedError('setSelectedIndex() has not been implemented.');
  }

  /// Visually deselects all tabs (e.g. while a non-tab screen like a profile
  /// page is on top, with the bar still visible).
  Future<void> clearSelectedIndex() {
    throw UnimplementedError('clearSelectedIndex() has not been implemented.');
  }

  /// Reconfigures the installed shell: `{'tabs': [...], 'theme': {...}}`.
  /// Each tab map may carry a title, SF Symbol names, and PNG icon bytes.
  Future<void> configureTabs(Map<String, Object?> payload) {
    throw UnimplementedError('configureTabs() has not been implemented.');
  }
}
