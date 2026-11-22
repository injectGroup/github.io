import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../theme/liquid_glass_style.dart';

/// Raw native iOS 26 platform view hosting Apple's `UIGlassEffect` material.
///
/// Purely decorative — hit testing defaults to transparent so Flutter
/// widgets layered above receive all taps. Only meaningful when
/// `LiquidGlassPlatform.supportsNativeGlass` is true; prefer
/// [AdaptiveGlassSurface] unless you specifically need the native tier and
/// have already checked that capability yourself.
///
/// Appearance is controlled by [style] (variant, tint, interface style) —
/// see [LiquidGlassStyle] for the native-tier fields. The view is created
/// once; later changes to [borderRadius] or [style], including a [Theme]
/// brightness change under [LiquidGlassInterfaceStyle.theme], update the
/// live view in place.
///
/// UIKit renders glass correctly only when the view and all its ancestors
/// are fully opaque and unmasked. Never wrap glass in [Opacity],
/// [AnimatedOpacity], [FadeTransition], or a clip such as [ClipRRect];
/// show and hide it with `LiquidGlassVisibility` instead.
///
/// Registered natively by `IosLiquidGlassPlugin` under [viewType].
class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    this.borderRadius = 32,
    this.style = LiquidGlassStyle.defaultStyle,
    this.hitTestBehavior = PlatformViewHitTestBehavior.transparent,
    this.onCreated,
    super.key,
  });

  static const String viewType = 'ios_liquid_glass/native_glass';

  /// Channel that updates live native views in place.
  @visibleForTesting
  static const MethodChannel updateChannel = MethodChannel(viewType);

  final double borderRadius;
  final LiquidGlassStyle style;
  final PlatformViewHitTestBehavior hitTestBehavior;

  /// Called when the native view has been created, in the same frame it
  /// first paints. Until then this widget paints nothing.
  final VoidCallback? onCreated;

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface> {
  int? _viewId;

  /// What the native view was created with; UiKitView reads creation params
  /// only once, so this must stay stable.
  Map<String, Object?>? _creationParams;

  /// What the native view currently shows.
  Map<String, Object?>? _appliedParams;

  Map<String, Object?> _latestParams = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LiquidGlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    _latestParams = <String, Object?>{
      'cornerRadius': widget.borderRadius,
      'variant': widget.style.nativeVariant.name,
      // ignore: deprecated_member_use_from_same_package
      'interactive': widget.style.nativeInteractive,
      'tintColor': widget.style.nativeTintColor?.toARGB32(),
      'interfaceStyle': widget.style.resolveNativeInterfaceStyle(context),
    };
    _creationParams ??= _latestParams;
    _pushUpdate();
  }

  void _pushUpdate() {
    final id = _viewId;
    if (id == null || mapEquals(_latestParams, _appliedParams)) return;
    _appliedParams = _latestParams;
    unawaited(
      LiquidGlassSurface.updateChannel
          .invokeMethod<void>('update', <String, Object?>{
            'id': id,
            ..._latestParams,
          })
          .catchError((Object error) {
            debugPrint('LiquidGlassSurface update failed: $error');
          }),
    );
  }

  void _onPlatformViewCreated(int id) {
    _viewId = id;
    _appliedParams = _creationParams;
    // Catch up on changes made while creation was in flight.
    _pushUpdate();
    widget.onCreated?.call();
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType: LiquidGlassSurface.viewType,
      hitTestBehavior: widget.hitTestBehavior,
      creationParams: _creationParams,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: _onPlatformViewCreated,
    );
  }
}
