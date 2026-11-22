import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ios_liquid_glass_platform_interface.dart';

/// Method-channel implementation of [IosLiquidGlassPlatform].
class MethodChannelIosLiquidGlass extends IosLiquidGlassPlatform {
  MethodChannelIosLiquidGlass() {
    methodChannel.setMethodCallHandler(_handleMethodCall);
  }

  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel(
    'ios_liquid_glass/native_tab_shell',
  );

  final StreamController<int> _tabSelected = StreamController<int>.broadcast();

  @override
  Stream<int> get onTabSelected => _tabSelected.stream;

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method == 'selectTab') {
      final raw = call.arguments;
      final index = raw is int ? raw : (raw as num?)?.toInt();
      if (index != null) _tabSelected.add(index);
    }
  }

  @override
  Future<void> dartReady() => methodChannel.invokeMethod<void>('dartReady');

  @override
  Future<void> installShell(List<Map<String, Object?>> tabs) =>
      methodChannel.invokeMethod<void>('installShell', tabs);

  @override
  Future<void> uninstallShell() =>
      methodChannel.invokeMethod<void>('uninstallShell');

  @override
  Future<void> setTabBarVisible(bool visible) =>
      methodChannel.invokeMethod<void>('setTabBarVisible', visible);

  @override
  Future<void> setSelectedIndex(int index) =>
      methodChannel.invokeMethod<void>('setSelectedIndex', index);

  @override
  Future<void> clearSelectedIndex() =>
      methodChannel.invokeMethod<void>('clearSelectedIndex');

  @override
  Future<void> configureTabs(Map<String, Object?> payload) =>
      methodChannel.invokeMethod<void>('configureTabs', payload);
}
